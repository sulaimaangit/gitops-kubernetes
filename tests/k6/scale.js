// Pushes the API past its CPU target, so the autoscaler has to add pods.
import http from 'k6/http';
import { check } from 'k6';

export const options = {
  scenarios: {
    work: {
      executor: 'constant-arrival-rate',
      rate: Number(__ENV.RATE || 60),
      timeUnit: '1s',
      duration: __ENV.DURATION || '2m',
      preAllocatedVUs: 50,
      maxVUs: 200,
    },
  },
  noConnectionReuse: true,   // otherwise old connections never reach the new pods
  thresholds: { http_req_failed: ['rate==0'] },
};

export default function () {
  check(http.get('http://demo-api/api/primes/50000'), { 'right answer': (r) => r.status === 200 && r.json('count') === 5133 });
}
