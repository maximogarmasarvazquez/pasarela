'use client'

import dynamic from 'next/dynamic'
import type { ReactNode } from 'react'

const WalletProviders = dynamic(
  () => import('./providers').then((mod) => mod.Providers),
  {
    ssr: false,
    loading: () => <div>Cargando aplicación...</div>,
  }
)

export function ClientProviders({ children }: { children: ReactNode }) {
  return <WalletProviders>{children}</WalletProviders>
}
