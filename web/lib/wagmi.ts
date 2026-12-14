import { getDefaultConfig } from '@rainbow-me/rainbowkit'
import { http } from 'wagmi'
import { baseSepolia } from 'wagmi/chains'

const projectId =
  process.env.NEXT_PUBLIC_WC_PROJECT_ID &&
  process.env.NEXT_PUBLIC_WC_PROJECT_ID !== 'TU_PROJECT_ID_DE_REOWN'
    ? process.env.NEXT_PUBLIC_WC_PROJECT_ID
    : '3a8170812b534d0ff9d794f19a901d64' // fallback público de demo; reemplazar por el tuyo de Reown

export const config = getDefaultConfig({
  appName: 'Pasarela Web3',
  projectId,
  chains: [baseSepolia],
  transports: { [baseSepolia.id]: http() },
  ssr: true,
})
