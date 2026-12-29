import React, { useRef, useState } from 'react';
import { ArrowUp, Zap } from 'lucide-react';

interface TouchControlsProps {
  onMove: (x: number, y: number, sprint: boolean) => void;
  onJump: () => void;
}

export const TouchControls: React.FC<TouchControlsProps> = ({ onMove, onJump }) => {
  const padRef = useRef<HTMLDivElement | null>(null);
  const activePtrId = useRef<number | null>(null);
  const [knob, setKnob] = useState({ x: 0, y: 0 });
  const [sprinting, setSprinting] = useState(false);

  const emitStick = (clientX: number, clientY: number, sprintFlag = sprinting) => {
    const pad = padRef.current;
    if (!pad) return;
    const rect = pad.getBoundingClientRect();
    const cx = rect.left + rect.width / 2;
    const cy = rect.top + rect.height / 2;
    const maxR = rect.width * 0.36;

    let dx = clientX - cx;
    let dy = clientY - cy;
    const dist = Math.hypot(dx, dy);
    if (dist > maxR) {
      dx = (dx / dist) * maxR;
      dy = (dy / dist) * maxR;
    }
    setKnob({ x: dx, y: dy });
    onMove(dx / maxR, dy / maxR, sprintFlag);
  };

  const handlePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    activePtrId.current = e.pointerId;
    e.currentTarget.setPointerCapture(e.pointerId);
    emitStick(e.clientX, e.clientY);
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (activePtrId.current !== e.pointerId) return;
    emitStick(e.clientX, e.clientY);
  };

  const handlePointerUp = (e: React.PointerEvent<HTMLDivElement>) => {
    if (activePtrId.current !== e.pointerId) return;
    activePtrId.current = null;
    setKnob({ x: 0, y: 0 });
    onMove(0, 0, sprinting);
  };

  const toggleSprint = () => {
    const next = !sprinting;
    setSprinting(next);
    onMove(knob.x / 36, knob.y / 36, next);
  };

  return (
    <div className="fixed inset-x-0 bottom-16 z-20 flex items-end justify-between px-5 pointer-events-none md:hidden">
      {/* Virtual Thumbstick */}
      <div
        ref={padRef}
        role="application"
        aria-label="Movement thumbstick"
        onPointerDown={handlePointerDown}
        onPointerMove={handlePointerMove}
        onPointerUp={handlePointerUp}
        onPointerCancel={handlePointerUp}
        className="relative w-24 h-24 rounded-full pointer-events-auto touch-none flex items-center justify-center border border-[rgba(226,236,244,0.28)]"
        style={{ background: 'rgba(14, 21, 27, 0.72)' }}
      >
        <div
          className="w-10 h-10 rounded-full bg-[#e2a04f] border-2 border-[#0e151b] shadow-md"
          style={{ transform: `translate(${knob.x}px, ${knob.y}px)` }}
        />
      </div>

      {/* Action Buttons */}
      <div className="flex flex-col gap-2.5 pointer-events-auto">
        <button
          type="button"
          aria-label="Toggle Sprint"
          onClick={toggleSprint}
          className={`w-12 h-12 rounded-full flex items-center justify-center border transition-colors ${
            sprinting
              ? 'bg-[#e2a04f] text-[#11181e] border-[#e2a04f]'
              : 'bg-[rgba(14,21,27,0.78)] text-[#f2f5f7] border-[rgba(226,236,244,0.28)]'
          }`}
        >
          <Zap className="w-5 h-5" />
        </button>
        <button
          type="button"
          aria-label="Jump"
          onClick={onJump}
          className="w-14 h-14 rounded-full bg-[rgba(14,21,27,0.82)] active:bg-[#e2a04f] active:text-[#11181e] text-[#f2f5f7] border border-[rgba(226,236,244,0.3)] flex items-center justify-center"
        >
          <ArrowUp className="w-6 h-6" />
        </button>
      </div>
    </div>
  );
};
