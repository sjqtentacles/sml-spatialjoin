(* rtree.sml

   A functional Guttman R-tree (quadratic split, fan-out 2..4). Deterministic
   throughout: every heuristic tie is broken by a fixed rule, so the tree shape
   and all queries are reproducible and byte-identical under MLton and Poly/ML. *)

structure RTree :> RTREE =
struct
  type box = { xlo : real, ylo : real, xhi : real, yhi : real }
  type 'a entry = { id : int, box : box, value : 'a }

  exception Empty
  exception Box of string

  val minEntries = 2
  val maxEntries = 4

  (* ---- box algebra ---- *)

  fun box (xlo : real, ylo : real, xhi : real, yhi : real) =
    if xlo <= xhi andalso ylo <= yhi
    then { xlo = xlo, ylo = ylo, xhi = xhi, yhi = yhi }
    else raise Box "box: lo must not exceed hi"

  fun notNan (what, x, y) =
    if Real.isNan x orelse Real.isNan y
    then raise Box (what ^ ": coordinate is NaN") else ()

  fun point (x : real, y : real) =
    ( notNan ("point", x, y)
    ; { xlo = x, ylo = y, xhi = x, yhi = y } )

  fun area ({ xlo, ylo, xhi, yhi } : box) = (xhi - xlo) * (yhi - ylo)

  fun union (a : box, b : box) =
    { xlo = Real.min (#xlo a, #xlo b)
    , ylo = Real.min (#ylo a, #ylo b)
    , xhi = Real.max (#xhi a, #xhi b)
    , yhi = Real.max (#yhi a, #yhi b) }

  fun overlaps (a : box, b : box) =
    #xlo a <= #xhi b andalso #xlo b <= #xhi a
    andalso #ylo a <= #yhi b andalso #ylo b <= #yhi a

  fun contains (a : box, b : box) =
    #xlo a <= #xlo b andalso #xhi b <= #xhi a
    andalso #ylo a <= #ylo b andalso #yhi b <= #yhi a

  fun enlargement (a : box, b : box) = area (union (a, b)) - area a

  (* sqrt (dx^2 + dy^2). When the squares would overflow or underflow, both
     sides are scaled by a power of two first; that is exact, so equal distances
     still compare equal. *)
  local
    fun pow2 0 = 1.0
      | pow2 n = 2.0 * pow2 (n - 1)
    val big = pow2 600
    val small = 1.0 / big
    fun norm (x, y) = Math.sqrt (x * x + y * y)
  in
    fun hypot (dx, dy) =
      let val m = Real.max (dx, dy)
      in
        if m > 1E150 then big * norm (small * dx, small * dy)
        else if m < 1E~140 then small * norm (big * dx, big * dy)
        else norm (dx, dy)
      end
  end

  fun pointDist ((px, py), b : box) =
    let
      val () = notNan ("pointDist", px, py)
      val dx = if px < #xlo b then #xlo b - px
               else if px > #xhi b then px - #xhi b else 0.0
      val dy = if py < #ylo b then #ylo b - py
               else if py > #yhi b then py - #yhi b else 0.0
    in
      hypot (dx, dy)
    end

  (* Order for heuristic scores. The area of a huge or infinite box can be
     infinite or NaN, and an enlargement is then inf - inf = NaN, on which
     Real.compare raises; here NaN sorts last. *)
  fun compareScore (a : real, b : real) =
    if a < b then LESS
    else if a > b then GREATER
    else
      case (Real.isNan a, Real.isNan b) of
        (true, false) => GREATER
      | (false, true) => LESS
      | _ => EQUAL

  fun unionAll (b :: bs) = List.foldl union b bs
    | unionAll [] = raise Empty

  (* ---- tree structure ---- *)

  datatype 'a node =
      Leaf of 'a entry list
    | Branch of (box * 'a node) list

  type 'a rtree = { root : 'a node, n : int, nextId : int }

  val empty : 'a rtree = { root = Leaf [], n = 0, nextId = 0 }

  fun mbrOfNode (Leaf es) = unionAll (List.map #box es)
    | mbrOfNode (Branch cs) = unionAll (List.map #1 cs)

  (* ---- generic quadratic split over items with a box accessor ---- *)

  fun quadraticSplit (boxOf : 'b -> box, items : 'b list) =
    let
      val arr = Vector.fromList items
      val nI = Vector.length arr
      fun bx i = boxOf (Vector.sub (arr, i))

      (* PickSeeds: the pair with the largest dead space; ties -> lowest (i,j) *)
      fun seeds () =
        let
          fun overJ (i, j, best) =
            if j >= nI then best
            else
              let
                val d = area (union (bx i, bx j)) - area (bx i) - area (bx j)
                val best' =
                  case best of
                    NONE => SOME (i, j, d)
                  | SOME (_, _, bd) =>
                      if d > bd then SOME (i, j, d) else best
              in overJ (i, j + 1, best') end
          fun overI (i, best) =
            if i >= nI then best else overI (i + 1, overJ (i, i + 1, best))
        in
          case overI (0, NONE) of
            SOME (i, j, _) => (i, j)
          | NONE => (0, 0)  (* unreachable: items has >= 2 elements *)
        end

      val (si, sj) = seeds ()
      val seedItem1 = Vector.sub (arr, si)
      val seedItem2 = Vector.sub (arr, sj)
      val rest0 =
        List.filter (fn k => k <> si andalso k <> sj)
                    (List.tabulate (nI, fn k => k))

      (* choose the next item to assign: max |enlargement difference|, ties ->
         earliest position in `rest`; returns (chosenIdx, restWithout). *)
      fun pickNext (rest, g1mbr, g2mbr) =
        let
          fun diff k =
            Real.abs (enlargement (g1mbr, bx k) - enlargement (g2mbr, bx k))
          fun loop ([], best, _) = best
            | loop (k :: ks, best, bestD) =
                let val d = diff k
                in if d > bestD then loop (ks, k, d)
                   else loop (ks, best, bestD) end
          val chosen =
            case rest of
              [] => raise Empty
            | k0 :: ks => loop (ks, k0, diff k0)
          val rest' = List.filter (fn k => k <> chosen) rest
        in
          (chosen, rest')
        end

      (* prefer group 1? least enlargement, then least area, then fewer entries *)
      fun preferG1 (k, g1mbr, g2mbr, n1, n2) =
        let
          val e1 = enlargement (g1mbr, bx k)
          val e2 = enlargement (g2mbr, bx k)
        in
          case compareScore (e1, e2) of
            LESS => true
          | GREATER => false
          | EQUAL =>
              (case compareScore (area g1mbr, area g2mbr) of
                 LESS => true
               | GREATER => false
               | EQUAL => n1 <= n2)
        end

      fun assign (rest, g1, n1, g1mbr, g2, n2, g2mbr) =
        case rest of
          [] => (List.rev g1, List.rev g2)
        | _ =>
            let val remaining = List.length rest in
              if n1 + remaining <= minEntries then
                (List.rev g1 @ List.map (fn k => Vector.sub (arr, k)) rest,
                 List.rev g2)
              else if n2 + remaining <= minEntries then
                (List.rev g1,
                 List.rev g2 @ List.map (fn k => Vector.sub (arr, k)) rest)
              else
                let
                  val (k, rest') = pickNext (rest, g1mbr, g2mbr)
                  val itemBox = bx k
                  val item = Vector.sub (arr, k)
                in
                  if preferG1 (k, g1mbr, g2mbr, n1, n2) then
                    assign (rest', item :: g1, n1 + 1, union (g1mbr, itemBox),
                            g2, n2, g2mbr)
                  else
                    assign (rest', g1, n1, g1mbr,
                            item :: g2, n2 + 1, union (g2mbr, itemBox))
                end
            end
    in
      assign (rest0, [seedItem1], 1, bx si, [seedItem2], 1, bx sj)
    end

  fun nodeOfGroup (mkNode, boxOf, group) =
    (unionAll (List.map boxOf group), mkNode group)

  (* ---- insertion ---- *)

  datatype 'a insres =
      Keep of 'a node
    | Split of (box * 'a node) * (box * 'a node)

  (* choose the child subtree to descend: least enlargement, then least area,
     then lowest index. *)
  fun chooseChild (cs, b) =
    let
      fun better ((e1, a1), (e2, a2)) =
        case compareScore (e1, e2) of
          LESS => true
        | GREATER => false
        | EQUAL => compareScore (a1, a2) = LESS
      fun loop ([], _, _, bestI) = bestI
        | loop ((cb, _) :: rest, i, bestSc, bestI) =
            let val sc = (enlargement (cb, b), area cb)
            in if better (sc, bestSc) then loop (rest, i + 1, sc, i)
               else loop (rest, i + 1, bestSc, bestI) end
    in
      case cs of
        [] => 0
      | (cb0, _) :: rest =>
          loop (rest, 1, (enlargement (cb0, b), area cb0), 0)
    end

  fun replaceNth (xs, i, y) =
    let
      fun loop (_, []) = []
        | loop (j, x :: rest) = (if j = i then y else x) :: loop (j + 1, rest)
    in loop (0, xs) end

  fun removeNth (xs, i) =
    let
      fun loop (_, []) = []
        | loop (j, x :: rest) = if j = i then rest else x :: loop (j + 1, rest)
    in loop (0, xs) end

  fun insertEntry (Leaf es, e) =
        let val es' = es @ [e]
        in
          if List.length es' <= maxEntries then Keep (Leaf es')
          else
            let val (g1, g2) = quadraticSplit (#box, es')
            in Split (nodeOfGroup (Leaf, #box, g1),
                      nodeOfGroup (Leaf, #box, g2)) end
        end
    | insertEntry (Branch cs, e) =
        let
          val i = chooseChild (cs, #box e)
          val (_, cn) = List.nth (cs, i)
        in
          case insertEntry (cn, e) of
            Keep cn' =>
              let
                val cs' = replaceNth (cs, i, (mbrOfNode cn', cn'))
              in
                Keep (Branch cs')
              end
          | Split (c1, c2) =>
              let
                (* drop child i, add the two split children *)
                val cs' = removeNth (cs, i) @ [c1, c2]
              in
                if List.length cs' <= maxEntries then Keep (Branch cs')
                else
                  let val (g1, g2) = quadraticSplit (#1, cs')
                  in Split (nodeOfGroup (Branch, #1, g1),
                            nodeOfGroup (Branch, #1, g2)) end
              end
        end

  fun insert (tree : 'a rtree) (b, v) =
    let
      val { xlo, ylo, xhi, yhi } = b
      val () = if xlo <= xhi andalso ylo <= yhi then ()
               else raise Box "insert: malformed box"
      val e = { id = #nextId tree, box = b, value = v }
      val root' =
        case insertEntry (#root tree, e) of
          Keep nd => nd
        | Split (c1, c2) => Branch [c1, c2]
    in
      { root = root', n = #n tree + 1, nextId = #nextId tree + 1 }
    end

  fun fromList pairs = List.foldl (fn (bv, t) => insert t bv) empty pairs
  val bulkLoad = fromList

  fun isEmpty ({ n, ... } : 'a rtree) = n = 0
  fun size ({ n, ... } : 'a rtree) = n

  fun mbr (tree : 'a rtree) =
    if #n tree = 0 then NONE else SOME (mbrOfNode (#root tree))

  fun allEntries (Leaf es) = es
    | allEntries (Branch cs) = List.concat (List.map (fn (_, n) => allEntries n) cs)

  fun entries (tree : 'a rtree) =
    let
      val es = allEntries (#root tree)
      fun cmp (a : 'a entry, b : 'a entry) = Int.compare (#id a, #id b)
      (* insertion sort by id; small node fan-out keeps this cheap *)
      fun ins (x, []) = [x]
        | ins (x, y :: ys) = if cmp (x, y) = LESS then x :: y :: ys
                             else y :: ins (x, ys)
    in
      List.foldl ins [] es
    end

  fun depth (tree : 'a rtree) =
    let
      fun go (Leaf _) = 1
        | go (Branch cs) =
            1 + List.foldl Int.max 0 (List.map (fn (_, n) => go n) cs)
    in
      go (#root tree)
    end

  fun levelMBRs (tree : 'a rtree) =
    if #n tree = 0 then []
    else
      let
        (* BFS collecting node MBRs per level; stop before leaf entry boxes *)
        fun levelOf nodes =
          let
            val boxes = List.map mbrOfNode nodes
            val children =
              List.concat
                (List.map (fn n => case n of
                                     Leaf _ => []
                                   | Branch cs => List.map #2 cs) nodes)
          in
            if List.null children then [boxes]
            else boxes :: levelOf children
          end
      in
        levelOf [#root tree]
      end

  (* ---- queries ---- *)

  fun sortById es =
    let
      fun ins (x : 'a entry, []) = [x]
        | ins (x, y :: ys) = if #id x < #id y then x :: y :: ys
                             else y :: ins (x, ys)
    in
      List.foldl ins [] es
    end

  fun search q (tree : 'a rtree) =
    let
      fun go (Leaf es, acc) =
            List.foldl (fn (e, a) => if overlaps (#box e, q) then e :: a else a)
                       acc es
        | go (Branch cs, acc) =
            List.foldl
              (fn ((cb, n), a) => if overlaps (cb, q) then go (n, a) else a)
              acc cs
    in
      sortById (go (#root tree, []))
    end

  fun containedIn q (tree : 'a rtree) =
    let
      fun go (Leaf es, acc) =
            List.foldl
              (fn (e, a) => if contains (q, #box e) then e :: a else a) acc es
        | go (Branch cs, acc) =
            List.foldl
              (fn ((cb, n), a) => if overlaps (cb, q) then go (n, a) else a)
              acc cs
    in
      sortById (go (#root tree, []))
    end

  fun atPoint (x, y) (tree : 'a rtree) =
    let val q = point (x, y)
    in
      let
        fun go (Leaf es, acc) =
              List.foldl
                (fn (e, a) => if contains (#box e, q) then e :: a else a)
                acc es
          | go (Branch cs, acc) =
              List.foldl
                (fn ((cb, n), a) => if contains (cb, q) then go (n, a) else a)
                acc cs
      in
        sortById (go (#root tree, []))
      end
    end

  fun nearest (p as (px, py)) (tree : 'a rtree) =
    if (notNan ("nearest", px, py); #n tree = 0) then NONE
    else
      let
        (* candidate compare: nearer first, ties -> lower id *)
        fun better ((d1, e1 : 'a entry), (d2, e2)) =
          case Real.compare (d1, d2) of
            LESS => true
          | GREATER => false
          | EQUAL => #id e1 < #id e2
        fun consider (cand, best) =
          case best of
            NONE => SOME cand
          | SOME b => if better (cand, b) then SOME cand else best
        fun go (Leaf es, best) =
              List.foldl
                (fn (e, b) => consider ((pointDist (p, #box e), e), b)) best es
          | go (Branch cs, best) =
              (* visit children in ascending mindist for tighter pruning *)
              let
                val ordered =
                  sortChildren (List.map (fn (cb, n) => (pointDist (p, cb), n)) cs)
                fun loop ([], b) = b
                  | loop ((cd, n) :: rest, b) =
                      let
                        val bestD =
                          case b of SOME (bd, _) => bd | NONE => Real.posInf
                      in
                        if cd > bestD then b  (* and all later are >= cd *)
                        else loop (rest, go (n, b))
                      end
              in
                loop (ordered, best)
              end
        and sortChildren xs =
          let
            fun ins (x, []) = [x]
              | ins ((d, n), (d', n') :: ys) =
                  if d <= d' then (d, n) :: (d', n') :: ys
                  else (d', n') :: ins ((d, n), ys)
          in
            List.foldl ins [] xs
          end
      in
        case go (#root tree, NONE) of
          NONE => NONE
        | SOME (_, e) => SOME e
      end
end
