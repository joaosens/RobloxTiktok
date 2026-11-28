import { defineConfig, loadEnv } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";

export default defineConfig(({ mode }) => {
  const rootEnv = loadEnv(mode, "..", "");
  const port = Number(rootEnv.OVERLAY_PORT || process.env.OVERLAY_PORT || 5173);

  return {
    envDir: "..",
    plugins: [react(), tailwindcss()],
    server: {
      port: Number.isFinite(port) && port > 0 ? port : 5173,
      host: true,
    },
  };
});
