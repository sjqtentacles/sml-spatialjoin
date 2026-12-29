structure SpatialJoin :> SPATIALJOIN =
struct
  fun pointInPoly (px,py) poly =
    let (* x where the edge crosses the line y = py, always worked out from the
           lower end, so two polygons that share the edge agree on it. Rounding
           must not take it past the ends of the edge, out of the bounding box. *)
        fun crossing ((x1,y1), (x2,y2)) =
            let val x = if y1 < y2 then (x2-x1)*(py-y1)/(y2-y1)+x1
                        else (x1-x2)*(py-y2)/(y1-y2)+x2
                val (lo, hi) = if x1 < x2 then (x1, x2) else (x2, x1)
            in if x > hi then hi else if x < lo then lo else x end
        fun winding [] = false
          | winding [(x1,y1)] = false
          | winding ((x1,y1)::(x2,y2)::rest) =
            let val cond = (y1 <= py andalso py < y2) orelse (y2 <= py andalso py < y1)
                val hit = cond andalso px < crossing ((x1,y1), (x2,y2))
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
     point-in-polygon test. `search` returns hits in insertion order, so the ids
     per polygon are in input order. *)
  fun joinPointsIndexed points polys =
    let
      fun hasNan (x, y) = Real.isNan x orelse Real.isNan y
      (* a point with a NaN coordinate is inside nothing, and has no box *)
      val boxed = List.filter (fn (pt, _) => not (hasNan pt)) points
      val tree = RTree.fromList (List.map (fn (pt, id) => (RTree.point pt, (pt, id))) boxed)
      fun forPoly poly =
        if null boxed orelse null poly then []
        (* no usable bounding box to prune with: test every point *)
        else if List.exists (fn (x, y) => not (Real.isFinite x andalso Real.isFinite y)) poly then List.hd (joinPoints boxed [poly])
        else
          let val { xlo, ylo, xhi, yhi } = bbox poly
              val qbox = RTree.box (xlo, ylo, xhi, yhi)
              val hits = RTree.search qbox tree
              val inside = List.foldl
                (fn (e, acc) =>
                    let val (pt, id) = #value e
                    in if pointInPoly pt poly then id :: acc else acc end)
                [] hits
          in List.rev inside end
    in List.map forPoly polys end

  fun pointsInPoly points poly =
    let val ids = List.foldl (fn ((pt, id), acc) => if pointInPoly pt poly then id :: acc else acc) [] points
    in sortByKey (fn id => id) ids end
end
