# PDD AI Symptom Triage System — Baseline Load Test Report

## Executive Summary

- **Virtual Concurrent Users**: 100 Users
- **Test Duration**: 71.71 seconds (1 Minute Continuous)
- **Total Requests Processed**: 705 requests
- **Average Throughput (RPS)**: **9.83 req/sec**
- **Success Rate**: 6.52%

## Key Performance Indicators (KPIs)

| Performance Metric | Value |
|-------------------|-------|
| **Requests Per Second (RPS)** | `9.83 req/sec` |
| **Minimum Response Time (Fastest)** | `253.43 ms` |
| **Average Response Time** | `9403.99 ms` |
| **Maximum Response Time (Slowest)** | `10046.01 ms` (`10.05 s`) |
| **p50 Latency (50% of Users)** | `10011.15 ms` |
| **p90 Latency (90% of Users)** | `10028.18 ms` |
| **p95 Latency (95% of Users)** | `10030.66 ms` |
| **p99 Latency (99% of Users)** | `10035.48 ms` |

## Per-Endpoint Throughput & Response Time Breakdown

| Endpoint | Total Requests | RPS | Avg Response Time (ms) | Min (ms) | Max (ms) |
|----------|---------------|-----|-------------------------|----------|----------|
| `POST /api/auth/register` | 100 | 1.4 | 5986.33 | 253.43 | 10029.58 |
| `POST /api/auth/login` | 100 | 1.4 | 9733.89 | 758.68 | 10035.38 |
| `POST /api/triage` | 72 | 1.0 | 10013.95 | 10001.41 | 10034.77 |
| `GET /api/triage/history` | 144 | 2.0 | 10015.31 | 10000.13 | 10046.01 |
| `GET /api/auth/me` | 111 | 1.5 | 10015.42 | 10000.63 | 10038.62 |
| `GET /health` | 142 | 2.0 | 10015.41 | 10000.64 | 10039.83 |
| `POST /api/triage/interactive` | 36 | 0.5 | 10018.83 | 10000.08 | 10039.14 |
