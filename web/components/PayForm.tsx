'use client'

import { useEffect, useState } from 'react'
import { useAccount, useReadContract, useWriteContract, useWaitForTransactionReceipt } from 'wagmi'
import { formatUnits, keccak256, parseEventLogs, parseUnits, toHex } from 'viem'
import { GATEWAY, MERCHANT, TOKEN } from '@/lib/contracts'

export function PayForm() {
  const { address, isConnected } = useAccount()
  const [input, setInput] = useState('10')

  const { data: decimals } = useReadContract({ ...TOKEN, functionName: 'decimals' })
  const { data: symbol } = useReadContract({ ...TOKEN, functionName: 'symbol' })
  const { data: balance, refetch: refetchBalance } = useReadContract({
    ...TOKEN,
    functionName: 'balanceOf',
    args: address ? [address] : undefined,
    query: { enabled: !!address },
  })
  const { data: allowance, refetch: refetchAllowance } = useReadContract({
    ...TOKEN,
    functionName: 'allowance',
    args: address ? [address, GATEWAY.address] : undefined,
    query: { enabled: !!address },
  })

  const approve = useWriteContract()
  const pay = useWriteContract()
  const approveReceipt = useWaitForTransactionReceipt({ hash: approve.data })
  const payReceipt = useWaitForTransactionReceipt({ hash: pay.data })

  // TODO 1: refetch allowance cuando se confirma el approve
  useEffect(() => {
    if (approveReceipt.isSuccess) {
      refetchAllowance()
    }
  }, [approveReceipt.isSuccess, refetchAllowance])

  // TODO 2: refetch balance y allowance cuando se confirma el pago
  useEffect(() => {
    if (payReceipt.isSuccess) {
      refetchBalance()
      refetchAllowance()
    }
  }, [payReceipt.isSuccess, refetchBalance, refetchAllowance])

  if (!isConnected) return <p>Conectá tu wallet para pagar.</p>
  if (decimals === undefined) return <p>Cargando token...</p>

  // TODO 3: proteger parseUnits con try/catch si el texto no es un número
  let amount = 0n
  let amountError: string | null = null
  try {
    amount = parseUnits(input || '0', decimals)
    if (amount < 0n) amountError = 'El monto no puede ser negativo.'
  } catch {
    amountError = 'Monto inválido. Usá un número, por ejemplo 10 o 10.5.'
  }

  const needsApproval = (allowance ?? 0n) < amount

  // TODO 4: aprobar
  function onApprove() {
    if (amountError || amount === 0n) return
    approve.writeContract({
      ...TOKEN,
      functionName: 'approve',
      args: [GATEWAY.address, amount],
    })
  }

  // TODO 5: pagar con orderRef único
  function onPay() {
    if (amountError || amount === 0n) return
    const orderRef = keccak256(toHex(crypto.randomUUID()))
    pay.writeContract({
      ...GATEWAY,
      functionName: 'pay',
      args: [MERCHANT, amount, orderRef],
    })
  }

  // TODO 10: leer receiptId del evento PaymentReceived
  let receiptId: bigint | undefined
  if (payReceipt.isSuccess && payReceipt.data?.logs) {
    const logs = parseEventLogs({
      abi: GATEWAY.abi,
      logs: payReceipt.data.logs,
      eventName: 'PaymentReceived',
    })
    const first = logs[0] as unknown as { args?: { receiptId?: bigint } } | undefined
    receiptId = first?.args?.receiptId
  }

  const approvePending = approve.isPending || approveReceipt.isLoading
  const payPending = pay.isPending || payReceipt.isLoading
  const anyPending = approvePending || payPending

  const errorMessage =
    (approve.error?.message || pay.error?.message || '')?.split('\n')[0] || null

  return (
    <div className="card">
      <h2 style={{ marginTop: 0 }}>Pagar</h2>

      {/* TODO 6: mostrar saldo y símbolo */}
      <p className="muted">
        Saldo: {formatUnits((balance as bigint | undefined) ?? 0n, decimals)} {String(symbol ?? '')}
      </p>
      <p className="muted">
        Allowance actual: {formatUnits((allowance as bigint | undefined) ?? 0n, decimals)} {String(symbol ?? '')}
      </p>

      <div className="row">
        <label htmlFor="amount">Monto a pagar</label>
        <input
          id="amount"
          value={input}
          onChange={(e) => setInput(e.target.value)}
          placeholder="10"
          inputMode="decimal"
        />
        {amountError && <p className="error">{amountError}</p>}
      </div>

      <div className="row" style={{ display: 'flex', gap: 12, flexWrap: 'wrap' }}>
        {/* TODO 7: mostrar botón según needsApproval / TODO 8: deshabilitar mientras firma/confirma */}
        {needsApproval ? (
          <button onClick={onApprove} disabled={anyPending || !!amountError || amount === 0n}>
            {approvePending ? 'Aprobando...' : '1. Aprobar'}
          </button>
        ) : (
          <button onClick={onPay} disabled={anyPending || !!amountError || amount === 0n}>
            {payPending ? 'Pagando...' : '2. Pagar'}
          </button>
        )}
      </div>

      <div className="row">
        {approve.isPending && <p className="muted">Confirmá la aprobación en tu wallet...</p>}
        {approveReceipt.isLoading && approve.data && (
          <p className="muted">
            Aprobación enviada. Esperando confirmación...{' '}
            <a href={`https://sepolia.basescan.org/tx/${approve.data}`} target="_blank" rel="noreferrer">
              Ver en Basescan
            </a>
          </p>
        )}
        {approveReceipt.isSuccess && approve.data && (
          <p className="success">
            Aprobación confirmada.{' '}
            <a href={`https://sepolia.basescan.org/tx/${approve.data}`} target="_blank" rel="noreferrer">
              Ver tx
            </a>
          </p>
        )}

        {pay.isPending && <p className="muted">Confirmá el pago en tu wallet...</p>}
        {payReceipt.isLoading && pay.data && (
          <p className="muted">
            Pago enviado. Esperando confirmación...{' '}
            <a href={`https://sepolia.basescan.org/tx/${pay.data}`} target="_blank" rel="noreferrer">
              Ver en Basescan
            </a>
          </p>
        )}
        {payReceipt.isSuccess && pay.data && (
          <p className="success">
            Pago confirmado.
            {receiptId !== undefined ? ` ID del recibo (NFT): ${receiptId.toString()}.` : ''}{' '}
            <a href={`https://sepolia.basescan.org/tx/${pay.data}`} target="_blank" rel="noreferrer">
              Ver transacción en Basescan
            </a>
          </p>
        )}
      </div>

      {/* TODO 9: mostrar error */}
      {errorMessage && <p className="error">Error: {errorMessage}</p>}

      <p className="muted" style={{ marginTop: 16 }}>
        Comercio (merchant): <code>{MERCHANT}</code>
      </p>
    </div>
  )
}
