# mirai clusters support parallel operations and RNG streams

    Code
      clusterEvalQ(cluster, elephant())
    Condition
      Error in `checkForRemoteErrors()`:
      ! one node produced an error: Error in elephant(): could not find function "elephant"

---

    Code
      parLapply(cluster, 1:10, runif)
    Condition
      Error in `sendData.miraiNode()`:
      ! cluster is no longer active

