#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${PROJECT_ROOT}/config/k6-test-config.env"
K6_SCRIPT="${PROJECT_ROOT}/k6-datahub-performance-test.js"

print_usage() {
    cat << EOF
DataHub K6 Performance Test Runner

Usage: $0 [OPTIONS]

OPTIONS:
    -h, --help              Show this help message
    -c, --config FILE       Use custom config file (default: k6-test-config.env)
    -s, --smoke             Run smoke test (1 VU, 30s)
    -l, --load              Run full load test (default stages)
    -t, --stress            Run stress test (50 VUs, 5m)
    -d, --duration TIME     Override test duration (e.g., 1m, 30s)
    -v, --vus NUMBER        Override number of virtual users
    -o, --output FILE       Save results to file (JSON format)
    --url URL               Override DataHub URL
    --token TOKEN           Override DataHub token

EXAMPLES:
    # Run smoke test
    $0 --smoke

    # Run load test with custom config
    $0 --config my-config.env --load

    # Run custom test
    $0 --vus 10 --duration 2m

    # Run with specific DataHub instance
    $0 --url http://localhost:8080 --token YOUR_TOKEN_HERE

    # Save results to file
    $0 --load --output results.json

EOF
}

check_k6_installed() {
    if ! command -v k6 &> /dev/null; then
        echo "Error: k6 is not installed"
        echo "Install k6: brew install k6"
        echo "See https://k6.io/docs/getting-started/installation/"
        exit 1
    fi
}

load_config() {
    if [[ -f "$CONFIG_FILE" ]]; then
        echo "Loading configuration from: $CONFIG_FILE"
        set -a
        source "$CONFIG_FILE"
        set +a
    else
        echo "Warning: Config file not found: $CONFIG_FILE"
        echo "Using default values or command-line overrides"
    fi
}

TEST_MODE="default"
VUS=""
DURATION=""
OUTPUT_FILE=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            print_usage
            exit 0
            ;;
        -c|--config)
            CONFIG_FILE="$2"
            shift 2
            ;;
        -s|--smoke)
            TEST_MODE="smoke"
            shift
            ;;
        -l|--load)
            TEST_MODE="load"
            shift
            ;;
        -t|--stress)
            TEST_MODE="stress"
            shift
            ;;
        -d|--duration)
            DURATION="$2"
            shift 2
            ;;
        -v|--vus)
            VUS="$2"
            shift 2
            ;;
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        --url)
            export DATAHUB_URL="$2"
            shift 2
            ;;
        --token)
            export DATAHUB_TOKEN="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            print_usage
            exit 1
            ;;
    esac
done

check_k6_installed
load_config

K6_ARGS=""

case $TEST_MODE in
    smoke)
        echo "Running SMOKE TEST (1 VU, 30s)"
        K6_ARGS="--vus 1 --duration 30s"
        ;;
    stress)
        echo "Running STRESS TEST (50 VUs, 5m)"
        K6_ARGS="--vus 50 --duration 5m"
        ;;
    load)
        echo "Running LOAD TEST (default stages)"
        ;;
    default)
        echo "Running DEFAULT TEST"
        ;;
esac

if [[ -n "$VUS" ]]; then
    K6_ARGS="$K6_ARGS --vus $VUS"
fi

if [[ -n "$DURATION" ]]; then
    K6_ARGS="$K6_ARGS --duration $DURATION"
fi

if [[ -n "$OUTPUT_FILE" ]]; then
    K6_ARGS="$K6_ARGS --out json=$OUTPUT_FILE"
    echo "Results will be saved to: $OUTPUT_FILE"
fi

echo "=========================================="
echo "DataHub URL: ${DATAHUB_URL:-http://localhost:8080}"
echo "GraphQL Endpoint: ${DATAHUB_URL:-http://localhost:8080}/api/graphql"
echo "=========================================="
echo ""

K6_ENV_ARGS=()
[[ -n "$DATAHUB_URL" ]] && K6_ENV_ARGS+=(-e "DATAHUB_URL=$DATAHUB_URL")
[[ -n "$DATAHUB_TOKEN" ]] && K6_ENV_ARGS+=(-e "DATAHUB_TOKEN=$DATAHUB_TOKEN")
[[ -n "$TEST_URNS" ]] && K6_ENV_ARGS+=(-e "TEST_URNS=${TEST_URNS}")
[[ -n "$SEARCH_TERMS" ]] && K6_ENV_ARGS+=(-e "SEARCH_TERMS=${SEARCH_TERMS}")
[[ -n "$TEST_TAGS" ]] && K6_ENV_ARGS+=(-e "TEST_TAGS=${TEST_TAGS}")
[[ -n "$ENTITY_TYPES" ]] && K6_ENV_ARGS+=(-e "ENTITY_TYPES=${ENTITY_TYPES}")
[[ -n "$GLOSSARY_TERMS" ]] && K6_ENV_ARGS+=(-e "GLOSSARY_TERMS=${GLOSSARY_TERMS}")
[[ -n "$PLATFORMS" ]] && K6_ENV_ARGS+=(-e "PLATFORMS=${PLATFORMS}")
[[ -n "$PAGE_SIZE" ]] && K6_ENV_ARGS+=(-e "PAGE_SIZE=$PAGE_SIZE")
[[ -n "$MAX_PAGES" ]] && K6_ENV_ARGS+=(-e "MAX_PAGES=$MAX_PAGES")

echo "Running: k6 run with ${#K6_ENV_ARGS[@]} environment variables"
echo ""

k6 run $K6_ARGS "${K6_ENV_ARGS[@]}" "$K6_SCRIPT"

echo ""
echo "Test completed!"

if [[ -f "summary.json" ]]; then
    echo ""
    echo "Summary saved to: summary.json"
    echo "View metrics: cat summary.json | jq '.metrics'"
fi

if [[ -n "$OUTPUT_FILE" && -f "$OUTPUT_FILE" ]]; then
    echo "Detailed results saved to: $OUTPUT_FILE"
fi
