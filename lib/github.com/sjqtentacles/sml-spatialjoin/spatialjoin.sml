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
  fun joinPoints points polys =
    List.map (fn (pt, id) =>
      List.rev (List.foldl (fn (poly, acc) => if pointInPoly pt poly then id::acc else acc) [] polys)) points
end
