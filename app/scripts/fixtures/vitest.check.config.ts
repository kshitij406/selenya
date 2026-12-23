import { defineConfig } from 'vitest/config'

// Checks that read files written by the Flutter app. See mobile/tool/check_exports.sh.
export default defineConfig({
  test: { environment: 'node', include: ['scripts/fixtures/**/*.check.ts'] },
})
