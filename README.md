# sml-spatialjoin

[![CI](https://github.com/sjqtentacles/sml-spatialjoin/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-spatialjoin/actions/workflows/ci.yml)

Point-in-polygon testing and a simple point→polygon **spatial join** for
Standard ML, built on the winding-number / ray-crossing test.

## API

```sml
Spatialjoin.pointInPoly (px, py) polygon        (* bool *)
Spatialjoin.joinPoints labelledPoints polygons  (* per-polygon point ids *)
```

- `pointInPoly p poly` — true when point `p` lies inside the polygon given as a
  list of `(x, y)` vertices (implicitly closed).
- `joinPoints pts polys` — given points tagged with integer ids and a list of
  polygons, returns, for each polygon, the ids of the points that fall inside it.

```sml
val square = [(0.0,0.0),(2.0,0.0),(2.0,2.0),(0.0,2.0)]
Spatialjoin.pointInPoly (1.0, 1.0) square    (* true  *)
Spatialjoin.pointInPoly (3.0, 1.0) square    (* false *)
```

## Scope and limitations

- Simple polygons in the plane; the test uses the crossing-number rule. Behavior
  exactly on an edge/vertex is boundary-dependent and not guaranteed.
- Polygons are treated independently — there is no spatial index (R-tree/grid),
  so `joinPoints` is `O(points × polygons × vertices)`. See `sml-rtree` for
  indexed queries over large datasets.
- No holes/multipolygons, no geographic (lat/lon) correction — Cartesian
  coordinates only.

## Installing with smlpkg

```sh
smlpkg add github.com/sjqtentacles/sml-spatialjoin
smlpkg sync
```

Reference from your `.mlb`:

```
lib/github.com/sjqtentacles/sml-spatialjoin/spatialjoin.mlb
```

## Building and testing

```sh
make test        # MLton
make test-poly   # Poly/ML
make all-tests   # both
make clean
```

## Project layout

```
sml.pkg
Makefile
lib/github.com/sjqtentacles/sml-spatialjoin/
  spatialjoin.sig
  spatialjoin.sml   point-in-polygon + join
  spatialjoin.mlb
test/
  test.sml          inside/outside, multi-polygon join
```

## License

MIT. See [LICENSE](LICENSE).
