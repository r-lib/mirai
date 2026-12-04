# mirai and daemon inputs are validated

    Code
      mirai()
    Condition
      Error in `mirai()`:
      ! missing expression, perhaps wrap in {}?

---

    Code
      mirai(a, 1)
    Condition
      Error in `mirai()`:
      ! all `...` arguments must be named, unless supplying an environment

---

    Code
      mirai(a, foo = 1, 2)
    Condition
      Error in `mirai()`:
      ! all `...` arguments must be named, unless supplying an environment

---

    Code
      mirai(a, .args = list(1))
    Condition
      Error in `mirai()`:
      ! all items in `.args` must be named, unless supplying an environment

---

    Code
      mirai_map(1:2, identity)
    Condition
      Error in `mirai_map()`:
      ! No daemons set.
      Use e.g. `mirai::daemons(6)` to set 6 local daemons.

---

    Code
      daemons(url = "URL")
    Condition
      Error in `parse_url()`:
      ! 3 | Invalid argument

---

    Code
      daemons(-1)
    Condition
      Error in `daemons()`:
      ! the number of daemons must be zero or greater

---

    Code
      daemons(raw(0L))
    Condition
      Error in `daemons()`:
      ! `n` must be numeric, did you mean to provide `url`?

---

    Code
      daemons(1, dispatcher = "")
    Condition
      Error in `if (dispatcher) ...`:
      ! argument is not interpretable as logical

---

    Code
      daemons(url = local_url(), dispatcher = NA)
    Condition
      Error in `if (dispatcher) ...`:
      ! missing value where TRUE/FALSE needed

---

    Code
      daemons(url = host_url)
    Condition
      Error in `daemons()`:
      ! `url` must be of type character, not closure

---

    Code
      daemon("URL")
    Condition
      Error in `dial()`:
      ! 3 | Invalid argument

---

    Code
      launch_local(1L)
    Condition
      Error in `launch_local()`:
      ! daemons must be set to use this function

---

    Code
      race_mirai(list())
    Condition
      Error in `race_mirai()`:
      ! daemons must be set to use this function

---

    Code
      require_daemons()
    Condition
      Error in `require_daemons()`:
      ! No daemons set.
      Use e.g. `mirai::daemons(6)` to set 6 local daemons.

# daemon errors are independent of cli availability

    Code
      mirai:::stop_d(NULL)
    Condition
      Error:
      ! No daemons set.
      Use e.g. mirai::daemons(6) to set 6 local daemons.

---

    Code
      mirai:::stop_d("default")
    Condition
      Error:
      ! No daemons set for the 'default' compute profile.
      Use e.g. mirai::daemons(6, .compute = "default") to set 6 local daemons.

# conditions and developer interfaces retain their contracts

    Code
      everywhere({ })
    Condition
      Error in `everywhere()`:
      ! No daemons set.
      Use e.g. `mirai::daemons(6)` to set 6 local daemons.
