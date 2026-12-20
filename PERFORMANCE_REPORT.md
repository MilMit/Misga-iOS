# Filtering performance

An optimized Swift CLI ran on the x86_64 macOS 26.6.2 development VM. Tests/Benchmark/main.swift used the 25 synthetic differential fixtures and 20 repetitions. These measurements cover in-process evaluation on this host.

| Rules | Initialization | Calls | Median | 95th percentile | Maximum |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 43 | 2.124 ms | 500 | 0.137 ms | 0.293 ms | 0.618 ms |
| 943 | 4.721 ms | 500 | 1.006 ms | 2.789 ms | 33.740 ms |

Rule-file decoding took 13.874 ms. For the combined process, /usr/bin/time -l recorded 1.39 s elapsed, 0.85 s user CPU, 0.00 s system CPU and 6,500,352 bytes maximum resident set. Cold extension launch and A7 memory and CPU use need on-device measurements.
