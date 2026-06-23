structure Tests = struct open Harness structure S = SpatialJoin
fun run () = let
  val poly = [(0.0,0.0),(2.0,0.0),(2.0,2.0),(0.0,2.0)]
  val () = section "point-in-polygon join"
  val () = checkBool "inside" (true, S.pointInPoly (1.0,1.0) poly)
  val j = S.joinPoints [((1.0,1.0), 1)] [poly]
  val () = checkIntList "join id" ([1], List.hd j)
in Harness.run () end end
