    if (mshr.isFetch) {
      mshr.io.flush := false.B
      mshr.io.req <> fetchDemux.io.out(i)
      acquireArb.io.in(i) <> mshr.io.acquire
    } else {
      mshr.io.flush := io.flush
      mshr.io.req <> prefetchDemux.io.out(i - NumFetchMshr)
      prefetchArb.io.in(i - NumFetchMshr) <> mshr.io.acquire
    }
