import { ConnectButton } from '@rainbow-me/rainbowkit'
import { PayForm } from '@/components/PayForm'

export default function Home() {
  return (
    <main style={{ maxWidth: 720, margin: '40px auto', padding: '0 16px', fontFamily: 'system-ui, sans-serif' }}>
      <h1>Pasarela Web3</h1>
      <p style={{ color: '#555' }}>
        Pagá con tu token ERC-20 sobre Base Sepolia y recibí un NFT como comprobante.
      </p>
      <div style={{ margin: '20px 0' }}>
        <ConnectButton />
      </div>
      <PayForm />
    </main>
  )
}
