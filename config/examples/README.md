# Example Configuration Files

This directory contains example configuration files for different DataHub environments.

## Available Templates

### `local-config.env`
Configuration for local development DataHub instance.

**Use case:**
- Testing against local DataHub (http://localhost:8080)
- Development and debugging
- Quick iterations

**Usage:**
```bash
cp local-config.env ../k6-test-config.env
# Edit k6-test-config.env with your local URNs
./scripts/run-k6-test.sh --smoke
```

### `staging-config.env`
Template for staging environment testing.

**Use case:**
- Pre-production testing
- Integration testing
- Performance validation before production

**Usage:**
```bash
cp staging-config.env ../staging.env
# Edit staging.env with your staging details
./scripts/run-k6-test.sh --config config/staging.env --load
```

### `production-config.env`
Template for production environment testing.

**Use case:**
- Production performance monitoring
- Capacity planning
- Performance regression testing

**⚠️ WARNING**: Be careful with load levels in production!

**Usage:**
```bash
cp production-config.env ../production.env
# Edit production.env with your production details
# Start with low load!
./scripts/run-k6-test.sh --config config/production.env --smoke
```

## How to Create Your Configuration

### Option 1: Automatic Generation (Recommended)

Generate a configuration file automatically from your DataHub instance:

```bash
# Local instance
./scripts/fetch-datahub-urns.sh --generate-config --output config/k6-test-config.env

# Remote instance
export DATAHUB_URL=http://localhost:8080
export DATAHUB_TOKEN=your_token_here
./scripts/fetch-datahub-urns.sh --generate-config --output config/k6-test-config.env
```

This will:
- Fetch actual URNs from your DataHub
- Discover available tags
- Identify platforms
- Extract glossary terms
- Create a ready-to-use configuration

### Option 2: Manual Configuration

1. **Copy a template:**
   ```bash
   cp config/examples/local-config.env config/k6-test-config.env
   ```

2. **Edit the configuration:**
   ```bash
   vim config/k6-test-config.env
   ```

3. **Update these fields:**
   - `DATAHUB_URL`: Your DataHub instance URL
   - `DATAHUB_TOKEN`: Authentication token (if required)
   - `TEST_URNS`: Real URNs from your instance
   - `TEST_TAGS`: Actual tags in your instance
   - `PLATFORMS`: Platforms you use

4. **Test the configuration:**
   ```bash
   ./scripts/run-k6-test.sh --smoke
   ```

## Configuration Parameters

### Connection Settings

```bash
# Required
DATAHUB_URL=http://localhost:8080          # Your DataHub URL

# Optional (if authentication is enabled)
DATAHUB_TOKEN=your_token_here              # Access token
```

### Test Data

```bash
# URNs to test (JSON array)
TEST_URNS='["urn:li:dataset:(...)"]'

# Search terms that return results
SEARCH_TERMS='["user","revenue","customer"]'

# Tags/classifications that exist
TEST_TAGS='["PII","Deprecated","Verified"]'

# Entity types to test
ENTITY_TYPES='["DATASET","DASHBOARD","CHART"]'

# Glossary terms in your instance
GLOSSARY_TERMS='["Revenue","Customer","Metric"]'

# Data platforms you use
PLATFORMS='["snowflake","postgres","bigquery"]'
```

### Performance Tuning

```bash
# Number of results per page
PAGE_SIZE=20

# Maximum pages to retrieve in pagination test
MAX_PAGES=5
```

## Getting Real Data from Your Instance

### Fetch URNs

```bash
# Datasets
./scripts/fetch-datahub-urns.sh --entity DATASET --count 10

# Dashboards
./scripts/fetch-datahub-urns.sh --entity DASHBOARD --count 10

# Charts
./scripts/fetch-datahub-urns.sh --entity CHART --count 10
```

### Fetch All Metadata

```bash
./scripts/fetch-datahub-urns.sh --all
```

This will display:
- Available datasets
- Available dashboards
- Available charts
- Tags in use
- Platforms in use
- Glossary terms

## Best Practices

### For Local Development

- Use default URNs or generate from your local data
- No authentication typically needed
- Safe to use higher load levels for testing

### For Staging

- Use real staging data
- Mirror production configuration
- Test before promoting to production
- Use authentication

### For Production

- **Start with smoke tests** (--smoke)
- Use authentication
- Monitor DataHub closely during tests
- Run during off-peak hours
- Have rollback plan ready
- Gradually increase load:
  1. Smoke test (1 user)
  2. Light load (5 users, 1 min)
  3. Medium load (10 users, 2 min)
  4. Full load (if metrics look good)

## Multi-Environment Setup

Create separate configurations for each environment:

```bash
config/
├── k6-test-config.env              # Default (usually local)
├── local-config.env                # Local override
├── dev-config.env                  # Dev environment
├── staging-config.env              # Staging environment
├── production-config.env           # Production environment
└── examples/                       # Templates
```

### Testing Multiple Environments

```bash
# Test all environments
for env in local dev staging; do
  echo "Testing $env..."
  ./scripts/run-k6-test.sh \
    --config config/${env}-config.env \
    --smoke \
    --output ${env}-results.json
done
```

## Troubleshooting

### No URNs returned

**Problem:** `fetch-datahub-urns.sh` returns empty array

**Solutions:**
1. Check DataHub has ingested data
2. Verify connectivity: `curl $DATAHUB_URL/health`
3. Check authentication token is valid
4. Ensure you're using correct URL (with/without `/gms`)

### Authentication errors

**Problem:** 401 or 403 errors

**Solutions:**
1. Verify token is correct
2. Check token hasn't expired
3. Ensure token has read permissions
4. Test token manually:
   ```bash
   curl -H "Authorization: Bearer $DATAHUB_TOKEN" \
     $DATAHUB_URL/api/v2/graphql/health
   ```

### High error rates in tests

**Problem:** Error rate > 5%

**Solutions:**
1. Reduce concurrent users: `--vus 5`
2. Check DataHub instance health
3. Verify network connectivity
4. Review DataHub logs for errors
5. Ensure URNs in config are valid

## Security Notes

### Protecting Sensitive Data

**Never commit:**
- Production tokens
- Real production URNs (if sensitive)
- Passwords or secrets

**Safe to commit:**
- Template files (in examples/)
- Example URNs (non-production)
- Documentation

### .gitignore

The project includes `.gitignore` rules:
```gitignore
*.env              # Never commit env files
!examples/*.env    # Except templates in examples/
*-prod.env         # Extra protection for production
*-production.env   # Alternative naming
```

## Questions?

- Check the [main README](../../README.md)
- See [Quick Reference Guide](../../QUICK_REFERENCE.md)


