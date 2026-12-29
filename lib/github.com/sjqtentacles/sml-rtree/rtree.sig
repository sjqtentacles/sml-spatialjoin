(* rtree.sig

   An R-tree spatial index for axis-aligned 2-D rectangles (points are
   degenerate rectangles). Entries carry a payload of type 'a and an integer
   `id` assigned in insertion order, so query results pin to exact id sets.

   Construction is a functional Guttman R-tree with the quadratic split
   heuristic and a fixed fan-out (min 2, max 4 children per node). Every
   choice -- subtree selection, seed picking, and the split's PickNext -- breaks
   ties deterministically (least enlargement, then least area, then fewest
   entries, then lowest index), so the whole structure, its per-level MBRs and
   every query are reproducible and byte-identical under MLton and Poly/ML.
   There is no randomness. *)

signature RTREE =
sig
  (* An axis-aligned rectangle (minimum bounding rectangle). Requires
     xlo <= xhi and ylo <= yhi. *)
  type box = { xlo : real, ylo : real, xhi : real, yhi : real }

  type 'a rtree
  type 'a entry = { id : int, box : box, value : 'a }

  exception Empty
  (* malformed rectangle (lo > hi on some axis), or a NaN coordinate in a box,
     point or query. Infinite coordinates are allowed. *)
  exception Box of string

  (* ---- box algebra ---- *)
  val box      : real * real * real * real -> box  (* (xlo,ylo,xhi,yhi), checked *)
  val point    : real * real -> box                (* a degenerate rectangle *)
  val area     : box -> real
  val union    : box * box -> box
  val overlaps : box * box -> bool                 (* inclusive boundaries *)
  val contains : box * box -> bool                 (* does a contain b? *)
  val enlargement : box * box -> real              (* area(union a b) - area a *)

  (* least distance from a point to a rectangle (0 if inside) *)
  val pointDist : (real * real) * box -> real

  (* ---- construction ---- *)
  val empty    : 'a rtree
  val insert   : 'a rtree -> box * 'a -> 'a rtree  (* id = current size *)
  val fromList : (box * 'a) list -> 'a rtree       (* insert in list order *)
  (* bulk load; here a convenience alias that inserts in list order, so the
     resulting ids still match input positions. *)
  val bulkLoad : (box * 'a) list -> 'a rtree

  val isEmpty  : 'a rtree -> bool
  val size     : 'a rtree -> int

  (* Root MBR (bounding box of every entry); NONE iff empty. *)
  val mbr      : 'a rtree -> box option

  (* Every entry, in ascending id order. *)
  val entries  : 'a rtree -> 'a entry list

  (* MBRs grouped by tree level: result[0] = [rootMBR], result[1] = the MBRs of
     the root's children, etc. (leaf entry boxes are not a level). [] if empty. *)
  val levelMBRs : 'a rtree -> box list list

  (* maximum depth (a single leaf, including the empty tree, has depth 1). *)
  val depth    : 'a rtree -> int

  (* ---- queries (results in ascending id order) ---- *)

  (* entries whose box overlaps the query box *)
  val search      : box -> 'a rtree -> 'a entry list

  (* entries whose box is fully contained in the query box *)
  val containedIn : box -> 'a rtree -> 'a entry list

  (* entries that contain the query point *)
  val atPoint     : real * real -> 'a rtree -> 'a entry list

  (* the entry nearest the query point (ties -> lowest id); NONE iff empty *)
  val nearest     : real * real -> 'a rtree -> 'a entry option
end
