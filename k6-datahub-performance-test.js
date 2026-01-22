import http from 'k6/http';
import { check, group, sleep } from 'k6';
import { Rate, Trend, Counter } from 'k6/metrics';

const errorRate = new Rate('errors');
const queryDuration = new Trend('query_duration', true);
const successfulQueries = new Counter('successful_queries');
const failedQueries = new Counter('failed_queries');

export const options = {
  stages: [
    { duration: '30s', target: 5 },
    { duration: '1m', target: 10 },
    { duration: '30s', target: 20 },
    { duration: '1m', target: 10 },
    { duration: '30s', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<2000'],
    errors: ['rate<0.1'],
  },
};

const DATAHUB_URL = __ENV.DATAHUB_URL || 'http://localhost:8080';
const DATAHUB_TOKEN = __ENV.DATAHUB_TOKEN || '';
const GRAPHQL_ENDPOINT = `${DATAHUB_URL}/api/graphql`;

const TEST_CONFIG = {
  urns: JSON.parse(__ENV.TEST_URNS || '["urn:li:dataset:(urn:li:dataPlatform:snowflake,analytics.users,PROD)"]'),
  searchTerms: JSON.parse(__ENV.SEARCH_TERMS || '["user", "revenue", "customer", "order"]'),
  tags: JSON.parse(__ENV.TEST_TAGS || '["PII", "Deprecated", "Verified"]'),
  entityTypes: JSON.parse(__ENV.ENTITY_TYPES || '["DATASET", "DASHBOARD", "CHART"]'),
  glossaryTerms: JSON.parse(__ENV.GLOSSARY_TERMS || '["Revenue", "Customer", "Metric"]'),
  platforms: JSON.parse(__ENV.PLATFORMS || '["snowflake", "postgres", "bigquery"]'),
  pageSize: parseInt(__ENV.PAGE_SIZE || '20'),
  maxPages: parseInt(__ENV.MAX_PAGES || '5'),
};

function getHeaders() {
  const headers = {
    'Content-Type': 'application/json',
  };
  
  if (DATAHUB_TOKEN) {
    headers['Authorization'] = `Bearer ${DATAHUB_TOKEN}`;
  }
  
  return headers;
}

function executeGraphQL(query, variables = {}) {
  const payload = JSON.stringify({
    query: query,
    variables: variables,
  });
  
  const response = http.post(GRAPHQL_ENDPOINT, payload, {
    headers: getHeaders(),
  });
  
  const success = check(response, {
    'status is 200': (r) => r.status === 200,
    'response has data': (r) => {
      try {
        const body = JSON.parse(r.body);
        return body.data !== undefined && body.errors === undefined;
      } catch (e) {
        return false;
      }
    },
  });
  
  errorRate.add(!success);
  queryDuration.add(response.timings.duration);
  
  if (success) {
    successfulQueries.add(1);
  } else {
    failedQueries.add(1);
    console.log(`Query failed: ${response.status} - ${response.body}`);
  }
  
  return response;
}

export function setup() {
  console.log('=== DataHub Performance Test Configuration ===');
  console.log(`DataHub URL: ${DATAHUB_URL}`);
  console.log(`GraphQL Endpoint: ${GRAPHQL_ENDPOINT}`);
  console.log(`Test URNs: ${TEST_CONFIG.urns.length}`);
  console.log(`Search Terms: ${TEST_CONFIG.searchTerms.length}`);
  console.log(`Tags: ${TEST_CONFIG.tags.length}`);
  console.log(`Entity Types: ${TEST_CONFIG.entityTypes.length}`);
  console.log(`Page Size: ${TEST_CONFIG.pageSize}`);
  console.log('=============================================');
  
  const healthCheck = http.get(`${DATAHUB_URL}/health`);
  check(healthCheck, {
    'DataHub is healthy': (r) => r.status === 200,
  });
  
  return TEST_CONFIG;
}

export default function(data) {
  const testScenarios = [
    () => testQueryByUrn(data),
    () => testBasicSearch(data),
    () => testSearchByTags(data),
    () => testSearchByEntityType(data),
    () => testSearchByPlatform(data),
    () => testPaginatedSearch(data),
    () => testComplexSearch(data),
    () => testGetEntity(data),
  ];
  
  const scenario = testScenarios[Math.floor(Math.random() * testScenarios.length)];
  scenario();
  
  sleep(1);
}

function testQueryByUrn(data) {
  group('Query by URN', () => {
    const urn = data.urns[Math.floor(Math.random() * data.urns.length)];
    
    const query = `
      query getEntity($urn: String!) {
        entity(urn: $urn) {
          urn
          type
          ... on Dataset {
            name
            properties {
              name
              description
              qualifiedName
            }
            platform {
              name
            }
            tags {
              tags {
                tag {
                  name
                  description
                }
              }
            }
      glossaryTerms {
        terms {
          term {
            name
          }
        }
      }
          }
        }
      }
    `;
    
    const response = executeGraphQL(query, { urn });
    
    check(response, {
      'entity returned': (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.data?.entity !== null;
        } catch (e) {
          return false;
        }
      },
    });
  });
}

function testBasicSearch(data) {
  group('Basic Discovery Search', () => {
    const searchTerm = data.searchTerms[Math.floor(Math.random() * data.searchTerms.length)];
    
    const query = `
      query search($input: SearchInput!) {
        search(input: $input) {
          start
          count
          total
          searchResults {
            entity {
              urn
              type
              ... on Dataset {
                name
                platform {
                  name
                }
              }
            }
          }
        }
      }
    `;
    
    const variables = {
      input: {
        type: 'DATASET',
        query: searchTerm,
        start: 0,
        count: data.pageSize,
      },
    };
    
    const response = executeGraphQL(query, variables);
    
    check(response, {
      'search completed': (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.data?.search !== undefined;
        } catch (e) {
          return false;
        }
      },
      'has results count': (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.data?.search?.total >= 0;
        } catch (e) {
          return false;
        }
      },
    });
  });
}

function testSearchByTags(data) {
  group('Search by Tags/Classification', () => {
    const tag = data.tags[Math.floor(Math.random() * data.tags.length)];
    
    const query = `
      query searchAcrossEntities($input: SearchAcrossEntitiesInput!) {
        searchAcrossEntities(input: $input) {
          start
          count
          total
          searchResults {
            entity {
              urn
              type
              ... on Dataset {
                name
                tags {
                  tags {
                    tag {
                      name
                    }
                  }
                }
              }
            }
          }
        }
      }
    `;
    
    const variables = {
      input: {
        types: data.entityTypes,
        query: `tags:${tag}`,
        start: 0,
        count: data.pageSize,
      },
    };
    
    const response = executeGraphQL(query, variables);
    
    check(response, {
      'tag search completed': (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.data?.searchAcrossEntities !== undefined;
        } catch (e) {
          return false;
        }
      },
    });
  });
}

function testSearchByEntityType(data) {
  group('Search by Entity Type', () => {
    const entityType = data.entityTypes[Math.floor(Math.random() * data.entityTypes.length)];
    
    const query = `
      query searchAcrossEntities($input: SearchAcrossEntitiesInput!) {
        searchAcrossEntities(input: $input) {
          start
          count
          total
          searchResults {
            entity {
              urn
              type
            }
          }
        }
      }
    `;
    
    const variables = {
      input: {
        types: [entityType],
        query: '*',
        start: 0,
        count: data.pageSize,
      },
    };
    
    const response = executeGraphQL(query, variables);
    
    check(response, {
      'entity type search completed': (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.data?.searchAcrossEntities !== undefined;
        } catch (e) {
          return false;
        }
      },
      'all results match type': (r) => {
        try {
          const body = JSON.parse(r.body);
          const results = body.data?.searchAcrossEntities?.searchResults || [];
          return results.every(result => result.entity.type === entityType);
        } catch (e) {
          return false;
        }
      },
    });
  });
}

function testSearchByPlatform(data) {
  group('Search by Platform', () => {
    const platform = data.platforms[Math.floor(Math.random() * data.platforms.length)];
    
    const query = `
      query searchAcrossEntities($input: SearchAcrossEntitiesInput!) {
        searchAcrossEntities(input: $input) {
          start
          count
          total
          searchResults {
            entity {
              urn
              type
              ... on Dataset {
                platform {
                  name
                }
              }
            }
          }
        }
      }
    `;
    
    const variables = {
      input: {
        types: ['DATASET'],
        query: `platform:${platform}`,
        start: 0,
        count: data.pageSize,
      },
    };
    
    executeGraphQL(query, variables);
  });
}

function testPaginatedSearch(data) {
  group('Paginated Search - Max Records Test', () => {
    const query = `
      query searchAcrossEntities($input: SearchAcrossEntitiesInput!) {
        searchAcrossEntities(input: $input) {
          start
          count
          total
          searchResults {
            entity {
              urn
              type
            }
          }
        }
      }
    `;
    
    let totalRetrieved = 0;
    let currentPage = 0;
    const maxPages = data.maxPages;
    
    while (currentPage < maxPages) {
      const variables = {
        input: {
          types: data.entityTypes,
          query: '*',
          start: currentPage * data.pageSize,
          count: data.pageSize,
        },
      };
      
      const response = executeGraphQL(query, variables);
      
      const hasMore = check(response, {
        'pagination successful': (r) => {
          try {
            const body = JSON.parse(r.body);
            const results = body.data?.searchAcrossEntities?.searchResults || [];
            totalRetrieved += results.length;
            return results.length > 0;
          } catch (e) {
            return false;
          }
        },
      });
      
      if (!hasMore) break;
      currentPage++;
    }
    
    console.log(`Paginated search retrieved ${totalRetrieved} records across ${currentPage} pages`);
  });
}

function testComplexSearch(data) {
  group('Complex Search with Filters', () => {
    const searchTerm = data.searchTerms[Math.floor(Math.random() * data.searchTerms.length)];
    const platform = data.platforms[Math.floor(Math.random() * data.platforms.length)];
    
    const query = `
      query searchAcrossEntities($input: SearchAcrossEntitiesInput!) {
        searchAcrossEntities(input: $input) {
          start
          count
          total
          facets {
            field
            aggregations {
              value
              count
            }
          }
          searchResults {
            entity {
              urn
              type
              ... on Dataset {
                name
                platform {
                  name
                }
                properties {
                  description
                }
                tags {
                  tags {
                    tag {
                      name
                    }
                  }
                }
                glossaryTerms {
                  terms {
                    term {
                      name
                    }
                  }
                }
              }
            }
          }
        }
      }
    `;
    
    const variables = {
      input: {
        types: ['DATASET'],
        query: searchTerm,
        start: 0,
        count: data.pageSize,
        filters: [
          {
            field: 'platform',
            values: [platform],
          },
        ],
      },
    };
    
    const response = executeGraphQL(query, variables);
    
    check(response, {
      'complex search completed': (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.data?.searchAcrossEntities !== undefined;
        } catch (e) {
          return false;
        }
      },
      'facets returned': (r) => {
        try {
          const body = JSON.parse(r.body);
          return Array.isArray(body.data?.searchAcrossEntities?.facets);
        } catch (e) {
          return false;
        }
      },
    });
  });
}

function testGetEntity(data) {
  group('Get Entity by GUID/URN', () => {
    const urn = data.urns[Math.floor(Math.random() * data.urns.length)];
    
    const query = `
      query getDataset($urn: String!) {
        dataset(urn: $urn) {
          urn
          type
          name
          properties {
            name
            description
            qualifiedName
            customProperties {
              key
              value
            }
          }
          platform {
            urn
            name
          }
          tags {
            tags {
              tag {
                urn
                name
                description
              }
            }
          }
          glossaryTerms {
            terms {
              term {
                urn
                name
              }
            }
          }
          ownership {
            owners {
              owner {
                ... on CorpUser {
                  username
                }
                ... on CorpGroup {
                  name
                }
              }
            }
          }
          schemaMetadata {
            fields {
              fieldPath
              type
              description
            }
          }
        }
      }
    `;
    
    const response = executeGraphQL(query, { urn });
    
    check(response, {
      'dataset retrieved': (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.data?.dataset !== null;
        } catch (e) {
          return false;
        }
      },
      'has schema metadata': (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.data?.dataset?.schemaMetadata !== undefined;
        } catch (e) {
          return false;
        }
      },
    });
  });
}

export function handleSummary(data) {
  return {
    'stdout': textSummary(data, { indent: ' ', enableColors: true }),
    'summary.json': JSON.stringify(data, null, 2),
  };
}

function textSummary(data, options) {
  const indent = options?.indent || '';
  const lines = [];
  
  lines.push('\n' + indent + '========== DataHub Performance Test Summary ==========');
  lines.push(indent + `Test Duration: ${(data.state.testRunDurationMs / 1000).toFixed(2)}s`);
  lines.push(indent + `VUs: ${data.metrics.vus?.values?.value || 0}`);
  lines.push(indent + `Iterations: ${data.metrics.iterations?.values?.count || 0}`);
  lines.push('');
  lines.push(indent + 'HTTP Metrics:');
  lines.push(indent + `  Requests: ${data.metrics.http_reqs?.values?.count || 0}`);
  lines.push(indent + `  Duration (avg): ${(data.metrics.http_req_duration?.values?.avg || 0).toFixed(2)}ms`);
  lines.push(indent + `  Duration (p95): ${(data.metrics.http_req_duration?.values?.p95 || 0).toFixed(2)}ms`);
  lines.push(indent + `  Duration (max): ${(data.metrics.http_req_duration?.values?.max || 0).toFixed(2)}ms`);
  lines.push('');
  lines.push(indent + 'Query Metrics:');
  lines.push(indent + `  Successful: ${data.metrics.successful_queries?.values?.count || 0}`);
  lines.push(indent + `  Failed: ${data.metrics.failed_queries?.values?.count || 0}`);
  lines.push(indent + `  Error Rate: ${((data.metrics.errors?.values?.rate || 0) * 100).toFixed(2)}%`);
  lines.push(indent + '====================================================\n');
  
  return lines.join('\n');
}
