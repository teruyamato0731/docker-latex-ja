# Smoke parallelization experiment (not for merging)

P0: current sequential smoke tests, with measurement instrumentation.
P1: variant-level parallelism; both images already available.
P2: engine-level parallelism within each variant; build-only uses distinct containers and Dev Container shares HOME and TeX caches.
P3: both levels. Ordinary CI, Composite Action, Dockerfile, cache policy, publication gates remain unchanged. The study uses fixed released v0.5.0 image indexes, no registry writes. It does not measure build/cache export or full CI; estimate the effect on the smoke-test critical path separately. The warmup is excluded; four balanced rounds, fresh test workspaces/containers, warm image layers. Capture per-engine durations, variant durations, wall time, host vmstat and PSI snapshots. Four intentional engine failures in P3, one at a time. Successful variant PDFs retained only as study evidence; failed variant exports no PDFs. No digest publication.
