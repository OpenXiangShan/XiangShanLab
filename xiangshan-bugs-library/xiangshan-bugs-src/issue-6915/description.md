Port #6911 to kunminghu-v3, fixes #6885

The v3 frontend does not allow cross-page fetch, so there're no (gpaddr - (i << blkOffsetBits).U) fix, thus ICachePrefetchPipe does not need to be fixed in this port.
