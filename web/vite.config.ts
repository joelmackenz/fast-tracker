import { defineConfig } from 'vite'

export default defineConfig({
  // Lets the dev server read ../sample-data.
  server: { fs: { allow: ['..'] } },
})
