import React from 'react';
import { Compass, FolderCode } from 'lucide-react';

interface TitleOverlayProps {
  onStart: () => void;
  onOpenBlueprint: () => void;
}

export const TitleOverlay: React.FC<TitleOverlayProps> = ({ onStart, onOpenBlueprint }) => {
  return (
    <div className="fixed inset-0 z-20 flex flex-col justify-between pointer-events-none">
      {/* Measured atmospheric scrim over upper-left for sharp typographic legibility */}
      <div
        className="absolute inset-0 pointer-events-none"
        style={{
          background:
            'linear-gradient(120deg, rgba(10, 16, 22, 0.72) 0%, rgba(10, 16, 22, 0.24) 40%, rgba(10, 16, 22, 0.0) 68%, rgba(10, 16, 22, 0.28) 100%)',
        }}
      />

      <div className="relative z-10 flex flex-col items-start px-8 pt-10 md:px-14 md:pt-14 max-w-xl">
        {/* Bespoke inline SVG Alpine Emblem & Title Lockup */}
        <div className="flex items-center gap-4 mb-3">
          <svg
            viewBox="0 0 64 48"
            className="w-14 h-11 md:w-16 md:h-12 shrink-0"
            aria-hidden="true"
          >
            <path
              d="M4 42 L24 10 L36 28 L44 16 L60 42 Z"
              fill="rgba(14,21,27,0.85)"
              stroke="#e2a04f"
              strokeWidth="2.2"
              strokeLinejoin="round"
            />
            <path
              d="M24 10 L17 21 L24 18 L29 22 Z"
              fill="#e9f0f5"
            />
            <path
              d="M44 16 L39 24 L44 22 L48 25 Z"
              fill="#dce6ef"
            />
            <path
              d="M14 42 Q32 34 50 42"
              fill="none"
              stroke="#74b4d8"
              strokeWidth="2"
              strokeLinecap="round"
            />
          </svg>
          <div>
            <h1 className="font-display text-4xl md:text-6xl font-bold tracking-tight text-[#f2f5f7] leading-none text-shadow-world">
              Highvale
            </h1>
            <p className="text-xs md:text-sm tracking-[0.22em] uppercase text-[#c7d4de] mt-1.5 font-medium text-shadow-world">
              Godot 4.4 Open-World Alpine Engine
            </p>
          </div>
        </div>

        <p className="text-sm md:text-base text-[#d9e4ec] leading-relaxed max-w-md mt-2 mb-7 text-shadow-world">
          6 km × 6 km procedural terrain blueprint with hydraulic river erosion, waterfalls, cliff caverns, dynamic weather, and 340 flora, stone, and detail variants.
        </p>

        <div className="flex flex-wrap items-center gap-3 pointer-events-auto">
          <button
            type="button"
            data-start="true"
            onClick={onStart}
            className="inline-flex items-center gap-2.5 px-6 py-3 bg-[#e2a04f] hover:bg-[#ecaf62] text-[#11181e] font-semibold text-sm rounded-lg transition-colors whitespace-nowrap shrink-0 cursor-pointer shadow-lg focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#e2a04f]"
          >
            <Compass className="w-4 h-4" />
            Explore World
          </button>

          <button
            type="button"
            onClick={onOpenBlueprint}
            className="inline-flex items-center gap-2.5 px-5 py-3 bg-[rgba(14,21,27,0.88)] hover:bg-[rgba(28,39,49,0.96)] text-[#f2f5f7] font-medium text-sm rounded-lg border border-[rgba(226,236,244,0.22)] transition-colors whitespace-nowrap shrink-0 cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#74b4d8]"
          >
            <FolderCode className="w-4 h-4 text-[#74b4d8]" />
            Godot Blueprint &amp; Workflow
          </button>
        </div>
      </div>

      {/* Flat borderless inline control hint at bottom safe margin */}
      <div className="relative z-10 px-8 pb-6 md:px-14 md:pb-8 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs md:text-sm text-[#c7d4de] text-shadow-world">
        <span>WASD / Arrows Move</span>
        <span aria-hidden="true">·</span>
        <span>Shift Sprint</span>
        <span aria-hidden="true">·</span>
        <span>Space Jump</span>
        <span aria-hidden="true">·</span>
        <span>Drag Mouse Look</span>
        <span aria-hidden="true">·</span>
        <span>Esc Pause</span>
      </div>
    </div>
  );
};
