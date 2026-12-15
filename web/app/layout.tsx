import type { Metadata } from 'next'
import { ClientProviders } from './client-providers'
import './globals.css'

export const metadata: Metadata = {
  title: 'Pasarela Web3',
  description: 'Frontend de la pasarela de pagos sobre Base Sepolia',
}

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode
}>) {
  return (
    <html lang="es">
      <body>
        <ClientProviders>{children}</ClientProviders>
      </body>
    </html>
  )
}
