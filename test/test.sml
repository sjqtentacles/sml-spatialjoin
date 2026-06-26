structure Tests = struct open Harness structure S = SpatialJoin
fun run () = let
  val poly = [(0.0,0.0),(2.0,0.0),(2.0,2.0),(0.0,2.0)]
  val () = section "point-in-polygon"
  val () = checkBool "inside" (true, S.pointInPoly (1.0,1.0) poly)
  val () = checkBool "outside" (false, S.pointInPoly (3.0,1.0) poly)
  val () = checkBool "far outside" (false, S.pointInPoly (~5.0,~5.0) poly)

  val () = section "bbox"
  val b = S.bbox poly
  val () = checkReal "xlo" (0.0, #xlo b)
  val () = checkReal "ylo" (0.0, #ylo b)
  val () = checkReal "xhi" (2.0, #xhi b)
  val () = checkReal "yhi" (2.0, #yhi b)
  val () = checkRaises "bbox [] raises" (fn () => S.bbox [])

  val () = section "joinPoints (per polygon)"
  val j = S.joinPoints [((1.0,1.0), 1)] [poly]
  val () = checkIntList "single point in single poly" ([1], List.hd j)

  (* two polygons, four points *)
  val polyA = [(0.0,0.0),(2.0,0.0),(2.0,2.0),(0.0,2.0)]       (* x,y in [0,2] *)
  val polyB = [(5.0,5.0),(7.0,5.0),(7.0,7.0),(5.0,7.0)]       (* x,y in [5,7] *)
  val pts = [((1.0,1.0), 10), ((6.0,6.0), 20), ((1.5,0.5), 30), ((100.0,100.0), 40)]
  val res = S.joinPoints pts [polyA, polyB]
  val () = checkInt "two polygons -> two result lists" (2, List.length res)
  val () = checkIntList "polyA contains 10 and 30" ([10,30], List.nth (res, 0))
  val () = checkIntList "polyB contains 20" ([20], List.nth (res, 1))

  val () = section "joinPointsIndexed matches joinPoints"
  val resI = S.joinPointsIndexed pts [polyA, polyB]
  val () = checkInt "same number of lists" (List.length res, List.length resI)
  val () = checkIntList "polyA indexed" (List.nth (res, 0), List.nth (resI, 0))
  val () = checkIntList "polyB indexed" (List.nth (res, 1), List.nth (resI, 1))
  val () = checkIntList "indexed empty points" ([], List.hd (S.joinPointsIndexed [] [polyA]))

  val () = section "pointsInPoly (reverse query)"
  val () = checkIntList "ids in polyA (ascending)" ([10,30], S.pointsInPoly pts polyA)
  val () = checkIntList "ids in polyB" ([20], S.pointsInPoly pts polyB)
  val () = checkIntList "none in empty area"
             ([], S.pointsInPoly pts [(50.0,50.0),(51.0,50.0),(51.0,51.0),(50.0,51.0)])
in Harness.run () end end
