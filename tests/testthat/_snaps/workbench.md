# Posit Workbench fetch requires a server address off Workbench

    Code
      mirai:::posit_workbench_fetch("api/test")
    Condition
      Error in `mirai:::posit_workbench_fetch()`:
      ! can only be used from Posit Workbench

# Posit Workbench launch data and browser cookie fallback work

    Code
      mirai:::posit_workbench_data(cluster = "no-such")
    Condition
      Error in `pwb_data()`:
      ! cluster 'no-such' not found. Available: k8s-cluster

---

    Code
      mirai:::posit_workbench_data(resource_profile = "no-such")
    Condition
      Error in `pwb_data()`:
      ! resource profile 'no-such' not found. Available: small

---

    Code
      mirai:::posit_workbench_data()
    Condition
      Error in `pwb_data()`:
      ! can only be used from Posit Workbench

