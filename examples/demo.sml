(* demo.sml - point-in-polygon tests, a bounding box, and a naive vs.
   R-tree-indexed point->polygon join over a square and a triangle.
   Deterministic: identical output on every run and both compilers. *)

structure J = SpatialJoin

fun fmtR x = Real.fmt (StringCvt.FIX (SOME 4)) (if Real.== (x, 0.0) then 0.0 else x)

fun fmtPt (x, y) = "(" ^ fmtR x ^ "," ^ fmtR y ^ ")"

fun fmtIds ids = "[" ^ String.concatWith "," (List.map Int.toString ids) ^ "]"

val square = [(0.0,0.0),(10.0,0.0),(10.0,10.0),(0.0,10.0)]
val triangle = [(20.0,0.0),(30.0,0.0),(25.0,10.0)]

val () = print "Square [(0,0)-(10,0)-(10,10)-(0,10)] and\n"
val () = print "triangle [(20,0)-(30,0)-(25,10)]:\n\n"

val () = print "pointInPoly:\n"
val () =
  List.app
    (fn (p, poly, name) =>
       print ("  " ^ fmtPt p ^ " in " ^ name ^ " = "
              ^ Bool.toString (J.pointInPoly p poly) ^ "\n"))
    [((5.0,5.0), square, "square"),
     ((15.0,5.0), square, "square"),
     ((25.0,3.0), triangle, "triangle"),
     ((25.0,3.0), square, "square")]

val {xlo, ylo, xhi, yhi} = J.bbox square
val () = print ("\nbbox square = {xlo=" ^ fmtR xlo ^ ", ylo=" ^ fmtR ylo
                ^ ", xhi=" ^ fmtR xhi ^ ", yhi=" ^ fmtR yhi ^ "}\n")

val pts = [((5.0,5.0), 1),
           ((25.0,3.0), 2),
           ((~1.0,~1.0), 3),
           ((9.9,9.9), 4),
           ((25.0,9.0), 5)]

val naive = J.joinPoints pts [square, triangle]
val indexed = J.joinPointsIndexed pts [square, triangle]

val () = print "\njoinPoints [square, triangle]:\n"
val () = print ("  naive        = " ^ String.concatWith ", " (List.map fmtIds naive) ^ "\n")
val () = print ("  indexed      = " ^ String.concatWith ", " (List.map fmtIds indexed) ^ "\n")
val () = print ("  agree        = " ^ Bool.toString (naive = indexed) ^ "\n")

val inSquare = J.pointsInPoly pts square
val () = print ("\npointsInPoly square = " ^ fmtIds inSquare ^ "\n")
