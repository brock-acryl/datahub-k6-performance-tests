# DataHub K6 Performance Testing Suite

[![K6](https://img.shields.io/badge/k6-v0.48+-7D64FF.svg)](https://k6.io/)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

Comprehensive performance testing suite for DataHub GraphQL API using [K6](https://k6.io/). Test API response times, throughput, and reliability under various load conditions.

## 🚀 Quick Start

**Get started in 3 simple steps:**

```bash
# 1. Install dependencies
brew install k6 jq

# 2. Generate configuration from your DataHub instance
./scripts/fetch-datahub-urns.sh --generate-config --output config/k6-test-config.env

# 3. Run smoke test to verify setup
./scripts/run-k6-test.sh --smoke
```

## 📋 Table of Contents

- [Features](#-features)
- [Prerequisites](#-prerequisites)
- [Installation](#-installation)
- [Usage](#-usage)
- [Test Scenarios](#-test-scenarios)
- [Configuration](#-configuration)
- [Project Structure](#-project-structure)
- [License](#-license)

## ✨ Features

- **8 Comprehensive Test Scenarios** - Query by URN, search, filters, pagination, and more
- **Realistic Load Patterns** - Smoke, load, and stress test configurations
- **Automatic Configuration** - Fetch real URNs and metadata from your DataHub instance
- **Detailed Metrics** - Response times (p50, p95, p99), throughput, error rates
- **Multi-Environment Support** - Test dev, staging, and production instances
- **Flexible Configuration** - Environment variables and config files

## 📦 Prerequisites

- **K6** - Load testing tool ([Installation Guide](https://k6.io/docs/getting-started/installation/))
  ```bash
  # macOS
  brew install k6
  
  # Linux
  sudo gpg -k
  sudo gpg --no-default-keyring --keyring /usr/share/keyrings/k6-archive-keyring.gpg --keyserver hkp://keyserver.ubuntu.com:80 --recv-keys C5AD17C747E3415A3642D57D77C6C491D6AC1D69
  echo "deb [signed-by=/usr/share/keyrings/k6-archive-keyring.gpg] https://dl.k6.io/deb stable main" | sudo tee /etc/apt/sources.list.d/k6.list
  sudo apt-get update
  sudo apt-get install k6
  ```

- **jq** - JSON processor for helper scripts
  ```bash
  # macOS
  brew install jq
  
  # Linux
  sudo apt-get install jq
  ```

- **DataHub Instance** - Running DataHub with GraphQL API (v0.10.0+)

- **Authentication Token** (if required) - DataHub access token with read permissions

## 🛠 Installation

1. **Clone or download this repository:**

   ```bash
   git clone <repository-url>
   cd k6-tests-clean
   ```

2. **Make scripts executable:**

   ```bash
   chmod +x scripts/*.sh
   ```

3. **Verify k6 installation:**

   ```bash
   k6 version
   ```

## 🎯 Usage

### Basic Testing

```bash
# Quick validation (1 user, 30 seconds)
./scripts/run-k6-test.sh --smoke

# Standard load test (gradual ramp: 5→10→20→10→0 users)
./scripts/run-k6-test.sh --load

# Stress test (50 users, 5 minutes)
./scripts/run-k6-test.sh --stress
```

### Custom Testing

```bash
# Custom user count and duration
./scripts/run-k6-test.sh --vus 25 --duration 10m

# Test specific DataHub instance
./scripts/run-k6-test.sh \
  --url http://localhost:8080 \
  --token YOUR_TOKEN \
  --load

# Use custom config file
./scripts/run-k6-test.sh --config config/prod-config.env --load

# Save results to file
./scripts/run-k6-test.sh --load --output results.json
```

### Generate Configuration

```bash
# Fetch real data from your DataHub instance
./scripts/fetch-datahub-urns.sh --generate-config --output config/k6-test-config.env

# Fetch specific entity types
./scripts/fetch-datahub-urns.sh --entity DATASET --count 20

# Fetch all entity types
./scripts/fetch-datahub-urns.sh --all

# Test against remote instance
export DATAHUB_URL=http://localhost:8080
export DATAHUB_TOKEN=your_token_here
./scripts/fetch-datahub-urns.sh --generate-config
```

## 🎪 Test Scenarios

The test suite includes these comprehensive scenarios:

| Scenario | Description | Metrics |
|----------|-------------|---------|
| **Query by URN** | Direct entity lookup by unique identifier | Latency, cache efficiency |
| **Basic Discovery Search** | Full-text search across entities | Search speed, relevance |
| **Search by Tags** | Find entities with specific classifications | Filter performance |
| **Search by Entity Type** | Filter by DATASET, DASHBOARD, CHART, etc. | Type filtering speed |
| **Search by Platform** | Filter by data platform (Snowflake, BigQuery, etc.) | Platform query efficiency |
| **Paginated Search** | Test bulk data retrieval and pagination | Throughput, consistency |
| **Complex Search** | Multi-filter searches with facets | Complex query performance |
| **Get Entity Details** | Retrieve full entity metadata with relationships | Detail fetch speed |

## ⚙️ Configuration

### Environment Variables

Create a configuration file using `.env.example` as a template, or set environment variables:

```bash
# DataHub Connection
DATAHUB_URL=http://localhost:8080
DATAHUB_TOKEN=your_token_here

# Test Data
TEST_URNS='["urn:li:dataset:(...)","urn:li:dataset:(...)"]'
SEARCH_TERMS='["user","revenue","customer"]'
TEST_TAGS='["PII","Deprecated","Verified"]'
ENTITY_TYPES='["DATASET","DASHBOARD","CHART"]'
PLATFORMS='["snowflake","postgres","bigquery"]'

# Pagination Settings
PAGE_SIZE=20
MAX_PAGES=5
```

### Example Configurations

See `config/examples/` for:
- `local-config.env` - Local development setup
- `staging-config.env` - Staging environment template
- `production-config.env` - Production environment template

See `.env.example` for a complete template with all available variables.

## 📊 Interpreting Results

### Key Metrics

**Response Time (http_req_duration p95)**:
- ✅ **Good**: < 500ms
- ⚠️ **Acceptable**: 500ms - 2000ms
- ❌ **Poor**: > 2000ms

**Error Rate**:
- ✅ **Good**: < 1%
- ⚠️ **Acceptable**: 1% - 5%
- ❌ **Poor**: > 5%

**Throughput**:
- Requests per second (RPS)
- Data transfer rate (MB/s)

### Example Output

```
========== DataHub Performance Test Summary ==========
Test Duration: 210.45s
VUs: 20
Iterations: 842

HTTP Metrics:
  Requests: 842
  Duration (avg): 327.45ms
  Duration (p95): 645.23ms
  Duration (max): 1245.67ms

Query Metrics:
  Successful: 835
  Failed: 7
  Error Rate: 0.83%
====================================================
```

## 📁 Project Structure

```
k6-tests-clean/
├── README.md                           # This file
├── QUICK_REFERENCE.md                  # Quick reference guide
├── LICENSE                             # Apache 2.0 license
├── .gitignore                          # Git ignore rules
├── .env.example                        # Environment variables template
├── k6-datahub-performance-test.js     # Main K6 test script
│
├── scripts/                            # Helper scripts
│   ├── run-k6-test.sh                 # Test runner with presets
│   └── fetch-datahub-urns.sh          # Configuration generator
│
└── config/                             # Configuration files
    └── examples/                       # Example configurations
        ├── README.md                   # Configuration guide
        ├── local-config.env            # Local dev setup
        ├── staging-config.env          # Staging template
        └── production-config.env      # Production template
```

## 🐛 Troubleshooting

### Common Issues

**No URNs generated:**
```bash
# Check DataHub connection
curl http://localhost:8080/health

# Verify you have data
./scripts/fetch-datahub-urns.sh --all
```

**Authentication errors:**
```bash
# Test your token
curl -H "Authorization: Bearer $DATAHUB_TOKEN" \
  http://localhost:8080/api/v2/graphql/health
```

**High error rate:**
- Reduce concurrent users: `--vus 5`
- Check DataHub logs
- Verify network connectivity
- Scale up DataHub resources

## 📖 Resources

- **DataHub**: https://datahub.com/
- **K6 Documentation**: https://k6.io/docs/
- **DataHub GraphQL API**: https://docs.datahub.com/docs/api/graphql/overview
- **K6 Cloud**: https://k6.io/cloud/

## 📝 License

This project is licensed under the Apache License 2.0 - see the [LICENSE](LICENSE) file for details.

---

**Ready to start?** Run your first test now:

```bash
./scripts/fetch-datahub-urns.sh --generate-config
./scripts/run-k6-test.sh --smoke
```
