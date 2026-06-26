structure SpatialJoin :> SPATIALJOIN =
struct
  fun pointInPoly (px,py) poly =
    let fun winding [] = false
          | winding [(x1,y1)] = false
          | winding ((x1,y1)::(x2,y2)::rest) =
            let val cond = (y1 <= py andalso py < y2) orelse (y2 <= py andalso py < y1)
                val hit = cond andalso px < (x2-x1)*(py-y1)/(y2-y1+1E~9)+x1
            in if hit then not (winding ((x2,y2)::rest)) else winding ((x2,y2)::rest) end
    in case poly of [] => false | p::rest => winding (p::rest @ [p]) end

  exception Empty

  fun bbox [] = raise Empty
    | bbox ((x0,y0) :: rest) =
        List.foldl (fn ((x,y), {xlo,ylo,xhi,yhi}) =>
                      { xlo = Real.min (xlo, x), ylo = Real.min (ylo, y),
                        xhi = Real.max (xhi, x), yhi = Real.max (yhi, y) })
                   { xlo = x0, ylo = y0, xhi = x0, yhi = y0 } rest

  fun joinPoints points polys =
    List.map (fn poly =>
      List.rev (List.foldl (fn ((pt, id), acc) => if pointInPoly pt poly then id::acc else acc) [] points)) polys

  (* insertion sort by an integer key (ascending) *)
  fun sortByKey keyOf xs =
    let fun ins (x, []) = [x]
          | ins (x, y :: ys) = if keyOf x <= keyOf y then x :: y :: ys else y :: ins (x, ys)
    in List.foldr ins [] xs end

  (* Build an R-tree over the points (each a degenerate box), then for each
     polygon query its bounding box and keep only candidates that pass the exact
     point-in-polygon test. Result ids per polygon preserve input order. *)
  fun joinPointsIndexed points polys =
    let
      val tree = RTree.fromList (List.map (fn (pt, id) => (RTree.point pt, (pt, id))) points)
      val indexed =
        let fun go (_, [], acc) = acc
              | go (i, (_, id) :: rest, acc) = go (i + 1, rest, (id, i) :: acc)
        in go (0, points, []) end
      fun rank id = case List.find (fn (id', _) => id' = id) indexed of
                        SOME (_, i) => i | NONE => valOf Int.maxInt
      fun forPoly poly =
        if null points then []
        else
          let val { xlo, ylo, xhi, yhi } = bbox poly
              val qbox = RTree.box (xlo, ylo, xhi, yhi)
              val hits = RTree.search qbox tree
              val inside = List.foldl
                (fn (e, acc) =>
                    let val (pt, id) = #value e
                    in if pointInPoly pt poly then id :: acc else acc end)
                [] hits
          in sortByKey rank inside end
    in List.map forPoly polys end

  fun pointsInPoly points poly =
    let val ids = List.foldl (fn ((pt, id), acc) => if pointInPoly pt poly then id :: acc else acc) [] points
    in sortByKey (fn id => id) ids end
end
