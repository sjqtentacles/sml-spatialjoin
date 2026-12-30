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

  val () = section "sloped edges are exact"
  val () = checkBool "outside a thin triangle"
             (false, S.pointInPoly (499.9996, 0.0005) [(0.0,0.0),(1000.0,0.0),(1000.0,0.001)])
  val () = checkBool "inside a thin triangle"
             (true, S.pointInPoly (500.0004, 0.0005) [(0.0,0.0),(1000.0,0.0),(1000.0,0.001)])
  (* two triangles that share the edge (0,0)-(1,1) *)
  val lower = [(0.0,0.0),(1.0,0.0),(1.0,1.0)]
  val upper = [(0.0,0.0),(1.0,1.0),(0.0,1.0)]
  val () = checkBool "left of the shared edge: not in lower"
             (false, S.pointInPoly (0.2499999995, 0.25) lower)
  val () = checkBool "left of the shared edge: in upper"
             (true, S.pointInPoly (0.2499999995, 0.25) upper)
  val () = checkIntList "every point near the shared edge is in exactly one"
             ([], List.filter
                    (fn i => let val p = (real i / 97.0, real i / 97.0)
                             in S.pointInPoly p lower = S.pointInPoly p upper end)
                    (List.tabulate (97, fn i => i)))
  val e = 1E~9
  val () = checkBool "centre of a clockwise square of side 1e-9"
             (true, S.pointInPoly (e / 2.0, e / 2.0) [(0.0,0.0),(0.0,e),(e,e),(e,0.0)])

  val () = section "joinPointsIndexed matches joinPoints on odd input"
  fun same name (points, polys, expected) =
    ( checkIntList (name ^ ": joinPoints") (expected, List.concat (S.joinPoints points polys))
    ; checkIntList (name ^ ": indexed") (expected, List.concat (S.joinPointsIndexed points polys)) )
  val dups = [((1.0,1.0), 7), ((1.2,1.0), 8), ((1.4,1.0), 7)]
  val () = same "repeated ids" (dups, [poly], [7,8,7])
  val () = same "empty polygon" (dups, [[], poly], [7,8,7])
  val () = checkInt "empty polygon has a result" (2, List.length (S.joinPointsIndexed dups [[], poly]))
  val nan = 0.0 / 0.0
  val () = same "all-NaN polygon" (dups, [[(nan,nan),(nan,nan),(nan,nan)]], [])
  val () = same "NaN point" (((nan,1.0), 1) :: ((1.0,nan), 2) :: dups, [poly], [7,8,7])
  val () = same "polygon with one NaN vertex"
             ([((~50.0,1.0), 1), ((1.0,0.5), 2)], [[(0.0,0.0),(2.0,0.0),(2.0,2.0),(0.0,nan)]], [1,2])
  val () = same "edge that rounds past its end"
             ([((~1E~18,0.0), 1)], [[(~1E~17,0.0),(~1.0,~1.0),(~1E~17,1E~17)]], [])
  val inf = 1.0 / 0.0
  val () = checkBool "infinite polygon: indexed = joinPoints"
             (true, let val pts = [((~1.0,1.0), 1), ((1.0,1.0), 2), ((1.0,5.0), 3)]
                        val polys = [[(0.0,0.0),(inf,0.0),(inf,2.0),(0.0,2.0)]]
                    in S.joinPointsIndexed pts polys = S.joinPoints pts polys end)
in Harness.run () end end
