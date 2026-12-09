import { defineConfig } from 'vitest/config';
export default defineConfig({ test: { environment: 'jsdom', include: ['spec/javascript/admin_editors*.test.jsx', 'spec/javascript/analytics*.test.ts'] } });
