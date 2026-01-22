#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${PROJECT_ROOT}/config/k6-test-config.env"

# Load config file if it exists and variables aren't already set
if [[ -f "$CONFIG_FILE" && -z "$DATAHUB_URL" ]]; then
    echo "Loading configuration from: $CONFIG_FILE"
    set -a
    source "$CONFIG_FILE"
    set +a
fi

DATAHUB_URL="${DATAHUB_URL:-http://localhost:8080}"
DATAHUB_TOKEN="${DATAHUB_TOKEN:-}"
GRAPHQL_ENDPOINT="${DATAHUB_URL}/api/graphql"

print_usage() {
    cat << EOF
Fetch URNs from DataHub for K6 Testing

This script queries your DataHub instance to retrieve actual URNs, tags, platforms,
and other entities for use in performance testing.

Usage: $0 [OPTIONS]

OPTIONS:
    -h, --help              Show this help message
    -u, --url URL           DataHub URL (default: http://localhost:8080)
    -t, --token TOKEN       DataHub access token
    -e, --entity TYPE       Entity type to fetch (DATASET, DASHBOARD, CHART)
    -c, --count NUMBER      Number of entities to fetch (default: 10)
    -o, --output FILE       Output file (default: stdout)
    --all                   Fetch all entity types and metadata
    --generate-config       Generate complete k6-test-config.env file

EXAMPLES:
    # Fetch 10 dataset URNs
    $0 --entity DATASET --count 10

    # Generate complete test config
    $0 --generate-config --output k6-test-config.env

    # Fetch dashboards with authentication
    $0 --url http://localhost:8080 \\
       --token YOUR_TOKEN_HERE \\
       --entity DASHBOARD \\
       --count 20

EOF
}

make_graphql_request() {
    local query="$1"
    local headers=(-H "Content-Type: application/json")
    
    if [[ -n "$DATAHUB_TOKEN" ]]; then
        headers+=(-H "Authorization: Bearer $DATAHUB_TOKEN")
    fi
    
    curl -s -X POST "$GRAPHQL_ENDPOINT" \
        "${headers[@]}" \
        -d "{\"query\": $(echo "$query" | jq -Rs .)}"
}

fetch_entities() {
    local entity_type="$1"
    local count="${2:-10}"
    
    local query="query {
      searchAcrossEntities(input: {
        types: [${entity_type}],
        query: \"*\",
        start: 0,
        count: ${count}
      }) {
        searchResults {
          entity {
            urn
            type
            ... on Dataset {
              name
              platform { name }
            }
          }
        }
      }
    }"
    
    make_graphql_request "$query" | jq -r '.data.searchAcrossEntities.searchResults[].entity.urn'
}

fetch_tags() {
    local query="query {
      searchAcrossEntities(input: {
        types: [TAG],
        query: \"*\",
        start: 0,
        count: 50
      }) {
        searchResults {
          entity {
            ... on Tag {
              name
            }
          }
        }
      }
    }"
    
    make_graphql_request "$query" | jq -r '.data.searchAcrossEntities.searchResults[].entity.name' | head -20
}

fetch_platforms() {
    local query="query {
      searchAcrossEntities(input: {
        types: [DATASET],
        query: \"*\",
        start: 0,
        count: 100
      }) {
        facets {
          field
          aggregations {
            value
            count
          }
        }
      }
    }"
    
    make_graphql_request "$query" | \
        jq -r '.data.searchAcrossEntities.facets[] | select(.field == "platform") | .aggregations[].value' | \
        head -10
}

fetch_glossary_terms() {
    local query="query {
      searchAcrossEntities(input: {
        types: [GLOSSARY_TERM],
        query: \"*\",
        start: 0,
        count: 20
      }) {
        searchResults {
          entity {
            ... on GlossaryTerm {
              name
            }
          }
        }
      }
    }"
    
    make_graphql_request "$query" | jq -r '.data.searchAcrossEntities.searchResults[].entity.name'
}

generate_config_file() {
    local output_file="$1"
    
    echo "Fetching data from DataHub: $DATAHUB_URL"
    echo ""
    
    echo "Fetching dataset URNs..."
    local urns=$(fetch_entities "DATASET" 10 | jq -R . | jq -sc .)
    
    echo "Fetching tags..."
    local tags=$(fetch_tags | jq -R . | jq -sc .)
    if [[ "$tags" == "[]" || -z "$tags" ]]; then
        tags='["PII","Deprecated","Verified"]'
    fi
    
    echo "Fetching platforms..."
    local platforms=$(fetch_platforms | jq -R . | jq -sc .)
    if [[ "$platforms" == "[]" || -z "$platforms" ]]; then
        platforms='["snowflake","postgres","bigquery"]'
    fi
    
    echo "Fetching glossary terms..."
    local glossary_terms=$(fetch_glossary_terms | jq -R . | jq -sc .)
    if [[ "$glossary_terms" == "[]" || -z "$glossary_terms" ]]; then
        glossary_terms='["Revenue","Customer","Metric"]'
    fi
    
    cat > "$output_file" << EOF
# DataHub K6 Performance Test Configuration
# Generated on: $(date)

# DataHub Connection
DATAHUB_URL=${DATAHUB_URL}
DATAHUB_TOKEN=${DATAHUB_TOKEN}

# Test URNs - Actual URNs from your DataHub instance
TEST_URNS='${urns}'

# Search Terms - Common terms for search testing
SEARCH_TERMS='["user","revenue","customer","order","product","sales","analytics","metric","dimension"]'

# Tags - Actual tags from your DataHub instance
TEST_TAGS='${tags}'

# Entity Types - Types to test
ENTITY_TYPES='["DATASET","DASHBOARD","CHART","DATA_FLOW","DATA_JOB"]'

# Glossary Terms - Actual glossary terms from your instance
GLOSSARY_TERMS='${glossary_terms}'

# Platforms - Actual platforms from your DataHub instance
PLATFORMS='${platforms}'

# Pagination Settings
PAGE_SIZE=20
MAX_PAGES=5
EOF
    
    echo ""
    echo "Configuration file generated: $output_file"
    echo ""
    echo "Summary:"
    echo "  URNs: $(echo "$urns" | jq '. | length')"
    echo "  Tags: $(echo "$tags" | jq '. | length')"
    echo "  Platforms: $(echo "$platforms" | jq '. | length')"
    echo "  Glossary Terms: $(echo "$glossary_terms" | jq '. | length')"
}

ENTITY_TYPE=""
COUNT=10
OUTPUT_FILE=""
GENERATE_CONFIG=false
FETCH_ALL=false

while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            print_usage
            exit 0
            ;;
        -u|--url)
            DATAHUB_URL="$2"
            GRAPHQL_ENDPOINT="${DATAHUB_URL}/api/graphql"
            shift 2
            ;;
        -t|--token)
            DATAHUB_TOKEN="$2"
            shift 2
            ;;
        -e|--entity)
            ENTITY_TYPE="$2"
            shift 2
            ;;
        -c|--count)
            COUNT="$2"
            shift 2
            ;;
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        --generate-config)
            GENERATE_CONFIG=true
            shift
            ;;
        --all)
            FETCH_ALL=true
            shift
            ;;
        *)
            echo "Unknown option: $1"
            print_usage
            exit 1
            ;;
    esac
done

if ! command -v jq &> /dev/null; then
    echo "Error: jq is required but not installed"
    echo "Install: brew install jq (macOS) or apt-get install jq (Linux)"
    exit 1
fi

if $GENERATE_CONFIG; then
    output_file="${OUTPUT_FILE:-${PROJECT_ROOT}/config/k6-test-config-generated.env}"
    generate_config_file "$output_file"
    exit 0
fi

if [[ -z "$ENTITY_TYPE" && ! $FETCH_ALL ]]; then
    echo "Error: Must specify --entity TYPE or --generate-config or --all"
    echo ""
    print_usage
    exit 1
fi

if [[ -n "$ENTITY_TYPE" ]]; then
    urns=$(fetch_entities "$ENTITY_TYPE" "$COUNT")
    
    if [[ -n "$OUTPUT_FILE" ]]; then
        echo "$urns" > "$OUTPUT_FILE"
        echo "URNs saved to: $OUTPUT_FILE"
    else
        echo "$urns"
    fi
fi

if $FETCH_ALL; then
    echo "=== Datasets ==="
    fetch_entities "DATASET" 10
    echo ""
    echo "=== Dashboards ==="
    fetch_entities "DASHBOARD" 10
    echo ""
    echo "=== Charts ==="
    fetch_entities "CHART" 10
    echo ""
    echo "=== Tags ==="
    fetch_tags
    echo ""
    echo "=== Platforms ==="
    fetch_platforms
    echo ""
    echo "=== Glossary Terms ==="
    fetch_glossary_terms
fi
