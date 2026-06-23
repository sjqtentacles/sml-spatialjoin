signature SPATIALJOIN =
sig
  val pointInPoly : (real * real) -> (real * real) list -> bool
  val joinPoints : ((real * real) * int) list -> (real * real) list list -> int list list
end
