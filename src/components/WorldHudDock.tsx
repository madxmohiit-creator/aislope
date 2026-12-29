import React, { useState } from 'react';
import {
  ChevronDown,
  ChevronUp,
  Cloud,
  CloudFog,
  CloudLightning,
  CloudRain,
  CloudSnow,
  FolderCode,
  Pause,
  Play,
  RotateCcw,
  Sun,
} from 'lucide-react';
import { LANDMARKS, LandmarkId } from '../engine/worldScene';
import { WeatherMode, formatGameClock } from '../world/weather';

interface WorldHudDockProps {
  weather: WeatherMode;
  hour: number;
  autoCycle: boolean;
  activeLandmark: LandmarkId;
  onWeatherChange: (mode: WeatherMode) => void;
  onHourChange: (h: number) => void;
  onAutoCycleChange: (enabled: boolean) => void;
  onTeleport: (id: LandmarkId) => void;
  onOpenBlueprint: () => void;
  onPause: () => void;
  onReset: () => void;
}

const WEATHER_OPTIONS: Array<{ id: WeatherMode; label: string; icon: React.ReactNode }> = [
  { id: 'clear', label: 'Clear', icon: <Sun className="w-3.5 h-3.5" /> },
  { id: 'overcast', label: 'Cloudy', icon: <Cloud className="w-3.5 h-3.5" /> },
  { id: 'rain', label: 'Rain', icon: <CloudRain className="w-3.5 h-3.5" /> },
  { id: 'storm', label: 'Storm', icon: <CloudLightning className="w-3.5 h-3.5" /> },
  { id: 'snow', label: 'Snow', icon: <CloudSnow className="w-3.5 h-3.5" /> },
  { id: 'fog', label: 'Fog', icon: <CloudFog className="w-3.5 h-3.5" /> },
];

export const WorldHudDock: React.FC<WorldHudDockProps> = ({
  weather,
  hour,
  autoCycle,
  activeLandmark,
  onWeatherChange,
  onHourChange,
  onAutoCycleChange,
  onTeleport,
  onOpenBlueprint,
  onPause,
  onReset,
}) => {
  const [collapsed, setCollapsed] = useState(() =>
    typeof window !== 'undefined' ? window.innerWidth < 768 : false,
  );

  return (
    <div className="fixed bottom-4 left-1/2 -translate-x-1/2 z-30 flex flex-col items-center max-w-[95vw] pointer-events-none">
      {/* Collapse/Expand Toggle Tab */}
      <button
        type="button"
        onClick={() => setCollapsed((c) => !c)}
        aria-expanded={!collapsed}
        className="pointer-events-auto inline-flex items-center gap-1.5 px-3 py-1 rounded-t-lg text-[11px] font-medium text-[#d5e0e8] hover:text-white border border-b-0 border-[rgba(226,236,244,0.18)] cursor-pointer transition-colors"
        style={{ background: 'rgba(14, 21, 27, 0.90)' }}
      >
        {collapsed ? <ChevronUp className="w-3.5 h-3.5" /> : <ChevronDown className="w-3.5 h-3.5" />}
        {collapsed ? 'Show Controls' : 'Hide Controls'}
      </button>

      {/* Main Dock Panel */}
      {!collapsed && (
        <div
          className="pointer-events-auto flex flex-col md:flex-row md:flex-nowrap items-center justify-start md:justify-center gap-x-2.5 gap-y-2 px-3 py-2 rounded-xl border border-[rgba(226,236,244,0.18)] shadow-xl w-[94vw] md:w-auto max-w-[95vw] overflow-x-auto"
          style={{ background: 'rgba(14, 21, 27, 0.94)' }}
        >
          {/* Weather Segmented Controls */}
          <div className="flex items-center gap-1">
            {WEATHER_OPTIONS.map((opt) => {
              const active = weather === opt.id;
              return (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => onWeatherChange(opt.id)}
                  aria-label={`Weather ${opt.label}`}
                  className={`inline-flex items-center gap-1 px-2.5 py-1.5 rounded-md text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                    active
                      ? 'bg-[#e2a04f] text-[#11181e]'
                      : 'text-[#b7c6d2] hover:bg-[rgba(226,236,244,0.1)] hover:text-white'
                  }`}
                >
                  {opt.icon}
                  <span className="hidden sm:inline">{opt.label}</span>
                </button>
              );
            })}
          </div>

          <div className="hidden lg:block w-px h-6 bg-[rgba(226,236,244,0.16)]" />

          {/* Time of Day Slider */}
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => onAutoCycleChange(!autoCycle)}
              aria-label={autoCycle ? 'Pause Day Cycle' : 'Play Day Cycle'}
              className={`w-7 h-7 rounded-md flex items-center justify-center transition-colors cursor-pointer ${
                autoCycle
                  ? 'bg-[#74b4d8] text-[#0e151b]'
                  : 'bg-[rgba(226,236,244,0.08)] text-[#d5e0e8] hover:bg-[rgba(226,236,244,0.18)]'
              }`}
            >
              {autoCycle ? <Pause className="w-3.5 h-3.5" /> : <Play className="w-3.5 h-3.5" />}
            </button>
            <input
              type="range"
              aria-label="Time of day"
              min={0}
              max={23.95}
              step={0.1}
              value={hour}
              onChange={(e) => onHourChange(parseFloat(e.target.value))}
              className="alpine-slider w-20 sm:w-24 cursor-pointer"
            />
            <span className="font-mono-num text-xs text-[#e2ebf2] w-11 text-right">
              {formatGameClock(hour)}
            </span>
          </div>

          <div className="hidden lg:block w-px h-6 bg-[rgba(226,236,244,0.16)]" />

          {/* Landmark Fast Travel */}
          <div className="flex items-center gap-1">
            {(Object.keys(LANDMARKS) as LandmarkId[]).map((id) => (
              <button
                key={id}
                type="button"
                onClick={() => onTeleport(id)}
                className={`px-2.5 py-1.5 rounded-md text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                  activeLandmark === id
                    ? 'bg-[rgba(116,180,216,0.22)] text-[#a9d5ef]'
                    : 'text-[#9eb0be] hover:text-white hover:bg-[rgba(226,236,244,0.08)]'
                }`}
              >
                {LANDMARKS[id].label}
              </button>
            ))}
          </div>

          <div className="hidden lg:block w-px h-6 bg-[rgba(226,236,244,0.16)]" />

          {/* Godot Blueprint & Utility Actions */}
          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={onOpenBlueprint}
              className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-md text-xs font-semibold bg-[#213340] hover:bg-[#2c4354] text-[#a9d5ef] border border-[rgba(116,180,216,0.3)] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              <FolderCode className="w-3.5 h-3.5" />
              Godot Blueprint
            </button>
            <button
              type="button"
              onClick={onReset}
              aria-label="Reset Explorer"
              tabIndex={-1}
              className="w-7 h-7 rounded-md flex items-center justify-center text-[#b7c6d2] hover:bg-[rgba(226,236,244,0.12)] hover:text-white cursor-pointer"
            >
              <RotateCcw className="w-3.5 h-3.5" />
            </button>
            <button
              type="button"
              onClick={onPause}
              aria-label="Pause"
              tabIndex={-1}
              className="w-7 h-7 rounded-md flex items-center justify-center text-[#b7c6d2] hover:bg-[rgba(226,236,244,0.12)] hover:text-white cursor-pointer"
            >
              <Pause className="w-3.5 h-3.5" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
