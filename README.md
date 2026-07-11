# sml-spatialjoin

[![CI](https://github.com/sjqtentacles/sml-spatialjoin/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-spatialjoin/actions/workflows/ci.yml)

Point-in-polygon testing and point->polygon **spatial joins** for Standard ML,
built on the winding-number / ray-crossing test, with an optional R-tree-backed
join (via `sml-rtree`) for large datasets.

## API

```sml
SpatialJoin.pointInPoly (px, py) polygon            (* bool *)
SpatialJoin.bbox vertices                            (* {xlo,ylo,xhi,yhi} *)
SpatialJoin.joinPoints labelledPoints polygons        (* per-polygon point ids *)
SpatialJoin.joinPointsIndexed labelledPoints polygons (* same, R-tree accelerated *)
SpatialJoin.pointsInPoly labelledPoints polygon        (* ids inside one polygon *)
```

- `pointInPoly p poly` — true when point `p` lies inside the polygon given as a
  list of `(x, y)` vertices (implicitly closed).
- `bbox verts` — axis-aligned bounding box of a vertex list (raises `Empty` on `[]`).
- `joinPoints pts polys` — for each polygon, the ids of the points that fall
  inside it. Naive `O(points x polygons x vertices)`.
- `joinPointsIndexed pts polys` — identical result, but builds an R-tree over the
  points and queries each polygon's bounding box to prune candidates before the
  exact point-in-polygon test. Preferable for many points/polygons.
- `pointsInPoly pts poly` — reverse single-polygon query: ids inside `poly`, in
  ascending id order.

```sml
val square = [(0.0,0.0),(2.0,0.0),(2.0,2.0),(0.0,2.0)]
SpatialJoin.pointInPoly (1.0, 1.0) square    (* true  *)
SpatialJoin.pointInPoly (3.0, 1.0) square    (* false *)

val pts = [((1.0,1.0), 10), ((6.0,6.0), 20), ((1.5,0.5), 30)]
SpatialJoin.joinPoints pts [square]          (* [[10, 30]] *)
SpatialJoin.joinPointsIndexed pts [square]   (* [[10, 30]] — same, indexed *)
SpatialJoin.pointsInPoly pts square          (* [10, 30] *)
```

## Example

`make example` builds and runs [`examples/demo.sml`](examples/demo.sml), which
runs `pointInPoly` on a square and a triangle, takes the square's `bbox`,
joins a labelled point set against both polygons with `joinPoints` and
`joinPointsIndexed` to show they agree, and reverse-queries `pointsInPoly`
(output is byte-identical under MLton and Poly/ML):

```
Square [(0,0)-(10,0)-(10,10)-(0,10)] and
triangle [(20,0)-(30,0)-(25,10)]:

pointInPoly:
  (5.0000,5.0000) in square = true
  (15.0000,5.0000) in square = false
  (25.0000,3.0000) in triangle = true
  (25.0000,3.0000) in square = false

bbox square = {xlo=0.0000, ylo=0.0000, xhi=10.0000, yhi=10.0000}

joinPoints [square, triangle]:
  naive        = [1,4], [2,5]
  indexed      = [1,4], [2,5]
  agree        = true

pointsInPoly square = [1,4]
```

## Scope and limitations

- Simple polygons in the plane; the test uses the crossing-number rule. Behavior
  exactly on an edge/vertex is boundary-dependent and not guaranteed.
- No holes/multipolygons, no geographic (lat/lon) correction — Cartesian
  coordinates only.
- `joinPointsIndexed` prunes by bounding box only; a polygon's bounding box may
  admit candidates that the exact test then rejects (correctness is preserved;
  the win is candidate reduction).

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
  spatialjoin.sml   point-in-polygon + naive & R-tree joins
  spatialjoin.mlb   (now also references ../sml-rtree)
test/
  test.sml          inside/outside, bbox, multi-polygon join, indexed join
```

## License

MIT. See [LICENSE](LICENSE).
