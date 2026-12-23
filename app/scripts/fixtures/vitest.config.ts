import { defineConfig } from 'vitest/config'

// Separate from the app's test config so `pnpm test` keeps its count.
// Run: pnpm --filter @selenya/app exec vitest run --config scripts/fixtures/vitest.config.ts
export default defineConfig({
  test: { environment: 'node', include: ['scripts/fixtures/**/*.export.ts'] },
})
