def can2Bus(): Bool  = valid && !inflight && !waitSame && !waitReturn
def isFwdOld(): Bool = valid && (inflight || waitReturn)
def isFwdNew(): Bool = valid && !inflight && !waitReturn && waitSame
