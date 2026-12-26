// Steady requests during a rollout. Passes only if every single one succeeds.
import http from 'k6/http';
import { check } from 'k6';
import { Counter } from 'k6/metrics';

const answers = new Counter('answers');

export const options = {
  scenarios: {
    steady: {
      executor: 'constant-arrival-rate',
      rate: Number(__ENV.RATE || 100),
      timeUnit: '1s',
      duration: __ENV.DURATION || '75s',
      preAllocatedVUs: 20,
      maxVUs: 100,
    },
  },
  // A new connection per request is the harder case: each one can land on a closing pod.
  noConnectionReuse: true,
  thresholds: {
    http_req_failed: ['rate==0'],
    checks: ['rate==1'],
  },
};

export default function () {
  const answer = http.get('http://demo-api/api/version', { timeout: '5s' });
  check(answer, { 'answered': (r) => r.status === 200 });
  if (answer.status === 200) answers.add(1, { version: answer.json('version') });
}
