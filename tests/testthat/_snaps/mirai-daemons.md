# local daemon errors and task racing work

    Code
      launch_remote(1L, remote = remote_config(command = "echo", args = "invalid"))
    Condition
      Error:
      ! `.` must be an element of the character vector(s) supplied to `args`

---

    Code
      launch_remote(3L, remote = remote_config(command = "echo", args = list(c("test",
        "."), c("test", "."))))
    Condition
      Error in `launch_remote()`:
      ! `n` must equal the length of `args`, or either must be 1

# daemon compute profiles work

    Code
      mirai_map(1:2, "a function", .compute = "new")
    Condition
      Error in `mirai_map()`:
      ! `.f` must be of type function, not character

# URL-based daemon configurations work

    Code
      launch_remote(remote = ssh_config("ssh://127.0.0.1:5456", tunnel = TRUE))
    Condition
      Error in `apply_ssh_tunnel()`:
      ! SSH tunnelling requires daemons `url` hostname to be `127.0.0.1`

