# Quick Reference Guide

Fast reference for common commands and configurations.

## 🚀 One-Line Setup

```bash
# Complete setup and first test
./scripts/fetch-datahub-urns.sh --generate-config && ./scripts/run-k6-test.sh --smoke
```

## 📋 Common Commands

### Testing Commands

```bash
# Smoke test (quick validation)
./scripts/run-k6-test.sh --smoke

# Load test (standard)
./scripts/run-k6-test.sh --load

# Stress test
./scripts/run-k6-test.sh --stress

# Custom test
./scripts/run-k6-test.sh --vus 10 --duration 5m

# Save results
./scripts/run-k6-test.sh --load --output results.json
```

### Configuration Commands

```bash
# Generate config
./scripts/fetch-datahub-urns.sh --generate-config

# Fetch specific entity type
./scripts/fetch-datahub-urns.sh --entity DATASET --count 20

# View all metadata
./scripts/fetch-datahub-urns.sh --all

# Test remote instance
export DATAHUB_URL=http://localhost:8080
export DATAHUB_TOKEN=your_token
./scripts/fetch-datahub-urns.sh --generate-config
```

## ⚙️ Configuration Quick Reference

### Environment Variables

```bash
DATAHUB_URL=http://localhost:8080
DATAHUB_TOKEN=your_token_here
TEST_URNS='["urn:li:dataset:..."]'
SEARCH_TERMS='["user","revenue"]'
TEST_TAGS='["PII","Deprecated"]'
ENTITY_TYPES='["DATASET","DASHBOARD"]'
PLATFORMS='["snowflake","postgres"]'
PAGE_SIZE=20
MAX_PAGES=5
```

### Config File Locations

```
config/
├── k6-test-config.env              # Your main config (generated)
└── examples/
    ├── local-config.env            # Local template
    ├── staging-config.env          # Staging template
    └── production-config.env       # Production template
```

See `.env.example` for a complete template with all variables.

## 📊 Interpreting Results

### Response Time (p95)
- ✅ **< 500ms**: Excellent
- ⚠️ **500ms - 2000ms**: Acceptable
- ❌ **> 2000ms**: Poor, investigate

### Error Rate
- ✅ **< 1%**: Good
- ⚠️ **1% - 5%**: Acceptable
- ❌ **> 5%**: Poor, investigate

### Key Metrics to Watch

```bash
# View summary
cat summary.json | jq '.metrics.http_req_duration'
cat summary.json | jq '.metrics.errors'

# Check p95
jq '.metrics.http_req_duration.values.p95' summary.json

# Check error rate
jq '.metrics.errors.values.rate' summary.json
```

## 🔧 Troubleshooting

### Quick Fixes

```bash
# Check DataHub is running
curl http://localhost:8080/health

# Verify k6 installed
k6 version

# Verify jq installed
jq --version

# Test GraphQL endpoint
curl -X POST http://localhost:8080/api/graphql \
  -H "Content-Type: application/json" \
  -d '{"query": "{ __typename }"}'

# Check if you have data
./scripts/fetch-datahub-urns.sh --all
```

### Common Errors

**"k6: command not found"**
```bash
brew install k6
```

**"jq: command not found"**
```bash
brew install jq
```

**"No URNs found"**
```bash
# Check DataHub has data
curl -X POST http://localhost:8080/api/graphql \
  -H "Content-Type: application/json" \
  -d '{"query": "query { searchAcrossEntities(input: {types: [DATASET], query: \"*\", start: 0, count: 1}) { total } }"}'
```

**"High error rate"**
```bash
# Reduce load
./scripts/run-k6-test.sh --vus 5 --duration 1m

# Check DataHub logs
docker logs datahub-gms  # or kubectl logs
```

## 🎯 Test Scenarios

| Scenario | What it Tests | Key Metric |
|----------|--------------|------------|
| Query by URN | Direct entity lookup | Response time |
| Basic Search | Full-text search | Search speed |
| Search by Tags | Tag filtering | Filter performance |
| Entity Type Search | Type filtering | Type query speed |
| Platform Search | Platform filtering | Platform performance |
| Paginated Search | Bulk retrieval | Throughput |
| Complex Search | Multi-filter queries | Complex query speed |
| Get Entity Details | Full metadata fetch | Detail fetch time |

## 📁 File Locations

```
.
├── README.md                           # Main documentation
├── QUICK_REFERENCE.md                  # This file
├── .env.example                        # Environment variables template
├── k6-datahub-performance-test.js     # Test script
├── scripts/
│   ├── run-k6-test.sh                 # Test runner
│   └── fetch-datahub-urns.sh          # Config generator
└── config/
    ├── k6-test-config.env             # Your configuration (generated)
    └── examples/
        ├── README.md                   # Configuration guide
        ├── local-config.env            # Local template
        ├── staging-config.env          # Staging template
        └── production-config.env       # Production template
```

## 🔗 Quick Links

- **K6 Docs**: https://k6.io/docs/
- **DataHub Docs**: https://datahubproject.io/
- **DataHub GraphQL API**: https://datahubproject.io/docs/api/graphql/overview

## 💡 Pro Tips

### Baseline Testing
```bash
# Establish baseline
./scripts/run-k6-test.sh --load --output baseline.json

# Compare after changes
./scripts/run-k6-test.sh --load --output current.json
diff <(jq '.metrics.http_req_duration.values.p95' baseline.json) \
     <(jq '.metrics.http_req_duration.values.p95' current.json)
```

### Multi-Environment Testing
```bash
# Test all environments
for env in local staging prod; do
  ./scripts/run-k6-test.sh \
    --config config/${env}-config.env \
    --smoke \
    --output ${env}-results.json
done
```

### CI/CD Integration
```bash
# Run in pipeline
./scripts/fetch-datahub-urns.sh --generate-config
./scripts/run-k6-test.sh --load --output results.json

# Check thresholds
P95=$(jq '.metrics.http_req_duration.values.p95' summary.json)
if (( $(echo "$P95 > 2000" | bc -l) )); then
  echo "Performance regression detected!"
  exit 1
fi
```

---

**Need more help?** Check the [README.md](README.md) for detailed documentation.
