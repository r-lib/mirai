# render_profile validates raw compute options

    Code
      mirai:::render_executor(identity, profile = FALSE)
    Condition
      Error:
      ! invalid 'compute' chunk option; expected TRUE or a profile name

---

    Code
      mirai:::render_executor(identity, profile = 123)
    Condition
      Error:
      ! invalid 'compute' chunk option; expected TRUE or a profile name

---

    Code
      mirai:::render_executor(identity, profile = NA)
    Condition
      Error:
      ! invalid 'compute' chunk option; expected TRUE or a profile name

# render_executor evaluates function calls on a daemon

    Code
      mirai:::render_executor(sum, 1L, profile = "ghost")
    Condition
      Error in `require_daemons()`:
      ! No daemons set for the 'ghost' compute profile.
      Use e.g. `mirai::daemons(6, .compute = "ghost")` to set 6 local daemons.

# register_render requires a supporting renderer

    Code
      register_render()
    Condition
      Error:
      ! requires a knitr or litedown version that supports chunk routing

# check_daemon_namespace probes and caches renderer availability

    Code
      mirai:::check_daemon_namespace("nonsensepkg", "cn")
    Condition
      Error:
      ! compute profile 'cn' daemon does not have the 'nonsensepkg' package installed; install it there to evaluate routed chunks

---

    Code
      mirai:::check_daemon_namespace("nonsensepkg", NULL)
    Condition
      Error:
      ! compute profile 'default' daemon does not have the 'nonsensepkg' package installed; install it there to evaluate routed chunks

# register_render routes knitr chunks to daemons

    Code
      knit_chunk("1L", "compute: ghost")
    Condition
      Error in `require_daemons()`:
      ! No daemons set for the 'ghost' compute profile.
      Use e.g. `mirai::daemons(6, .compute = "ghost")` to set 6 local daemons.
    Output
      
      
    Message
      
      Quitting from :1-4 [unnamed-chunk-1]

---

    Code
      knit_chunk("stop('boom')", c("compute: kn", "error: false"))
    Condition
      Error:
      ! boom
    Output
      
      
    Message
      
      Quitting from :1-5 [unnamed-chunk-1]

# register_render routes litedown chunks to daemons

    Code
      fuse_chunk("1L", "compute: ghost")
    Condition
      Error in `require_daemons()`:
      ! No daemons set for the 'ghost' compute profile.
      Use e.g. `mirai::daemons(6, .compute = "ghost")` to set 6 local daemons.
    Message
      Quitting from #1-4 [chunk-1]

