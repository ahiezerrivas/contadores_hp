import { defineConfig, loadEnv } from 'vite'
import react from '@vitejs/plugin-react'

// https://vite.dev/config/
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), '')
  const apiUrl = `http://${env.VITE_API_HOST || '127.0.0.1'}:${env.VITE_API_PORT || '8001'}`
  const frontendPort = Number(env.VITE_FRONTEND_PORT || '5173')

  return {
    plugins: [react()],
    server: {
      host: env.VITE_FRONTEND_HOST || '0.0.0.0',
      port: frontendPort,
      proxy: {
        '/api': apiUrl,
        '/admin': apiUrl,
      },
    },
  }
})
