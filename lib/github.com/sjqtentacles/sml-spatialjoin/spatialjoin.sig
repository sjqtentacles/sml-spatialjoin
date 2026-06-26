signature SPATIALJOIN =
sig
  (* True when point `p` lies inside the polygon (list of (x,y) vertices,
     implicitly closed), by the winding/ray-crossing rule. *)
  val pointInPoly : (real * real) -> (real * real) list -> bool

  (* Axis-aligned bounding box of a set of vertices. Raises `Empty` on []. *)
  exception Empty
  val bbox : (real * real) list -> { xlo : real, ylo : real, xhi : real, yhi : real }

  (* For each polygon, the ids of the labelled points inside it (naive
     O(points * polygons * vertices)). *)
  val joinPoints : ((real * real) * int) list -> (real * real) list list -> int list list

  (* Same result as `joinPoints`, but builds an R-tree (sml-rtree) over the
     points and queries each polygon's bounding box to prune candidates before
     the exact point-in-polygon test. Ids within each polygon's result are in
     the same (input) order as `joinPoints`. *)
  val joinPointsIndexed : ((real * real) * int) list -> (real * real) list list -> int list list

  (* Reverse single-polygon query: ids of all labelled points inside `poly`,
     in ascending id order. *)
  val pointsInPoly : ((real * real) * int) list -> (real * real) list -> int list
end
