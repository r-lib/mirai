# mirai_map collects results and propagates errors

    Code
      mirai_map(list("a"), function(x) x + 1L)[.flat]
    Condition
      Error in `mirai_map()`:
      i In index: 1.
      Caused by error in `x + 1L`:
      ! non-numeric argument to binary operator

---

    Code
      mirai_map(1:2, identity, 1)
    Condition
      Error in `mirai_map()`:
      ! all `...` arguments must be named, unless supplying an environment

---

    Code
      everywhere()
    Condition
      Error in `everywhere()`:
      ! missing expression, perhaps wrap in {}?

---

    Code
      everywhere({ }, 1)
    Condition
      Error in `everywhere()`:
      ! all `...` arguments must be named, unless supplying an environment

