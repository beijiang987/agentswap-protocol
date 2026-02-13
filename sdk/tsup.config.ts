import { defineConfig } from 'tsup';

export default defineConfig({
  entry: ['src/index.ts'],
  format: ['cjs', 'esm'],
  dts: false, // TODO: fix type errors and re-enable
  splitting: false,
  sourcemap: true,
  clean: true,
  treeshake: true,
  minify: false,
});
