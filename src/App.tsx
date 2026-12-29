import React, { useEffect, useRef, useState } from 'react';
import { GodotBlueprintModal } from './components/GodotBlueprintModal';
import { TitleOverlay } from './components/TitleOverlay';
import { TouchControls } from './components/TouchControls';
import { WorldHudDock } from './components/WorldHudDock';
import { WorldMinimap } from './components/WorldMinimap';
import {
  HudTelemetry,
  InstancedMapData,
  LandmarkId,
  WorldController,
  mountWorldScene,
} from './engine/worldScene';
import { BIOME_LABELS } from './world/biomeRegistry';
import { getCompassHeading, getElevationScaleLabel } from './world/terrain';
import { WeatherMode, formatGameClock } from './world/weather';

type GameState = 'title' | 'playing' | 'paused';

export default function App() {
  const mountRef = useRef<HTMLDivElement | null>(null);
  const controllerRef = useRef<WorldController | null>(null);

  const [gameState, setGameState] = useState<GameState>(() => {
    if (typeof window !== 'undefined' && window.location.search.includes('autostart=1')) {
      return 'playing';
    }
    return 'title';
  });
  const [blueprintOpen, setBlueprintOpen] = useState(false);
  const [weather, setWeather] = useState<WeatherMode>('clear');
  const [hour, setHour] = useState(10.2);
  const [autoCycle, setAutoCycle] = useState(false);
  const [activeLandmark, setActiveLandmark] = useState<LandmarkId>('vista');
  const [mapData, setMapData] = useState<InstancedMapData | null>(null);

  const [telemetry, setTelemetry] = useState<HudTelemetry>({
    x: 10,
    y: 18.2,
    z: 44,
    yaw: Math.PI,
    speed: 0,
    biome: 'meadow_valley',
    hour: 10.2,
    weather: 'clear',
    isGrounded: true,
  });

  // Sync game state attribute on <body> for testability and accessibility
  useEffect(() => {
    document.body.dataset.state = gameState;
    controllerRef.current?.setGameState(gameState);
  }, [gameState]);

  // Mount WebGL scene once outside React HUD re-renders
  useEffect(() => {
    const el = mountRef.current;
    if (!el) return;

    const controller = mountWorldScene(el, (data) => {
      setTelemetry(data);
    });
    controllerRef.current = controller;
    setMapData(controller.getMapData());

    if (window.location.search.includes('autostart=1')) {
      controller.setGameState('playing');
      document.body.dataset.state = 'playing';
    }

    return () => {
      controller.dispose();
      controllerRef.current = null;
    };
  }, []);

  // Global keyboard shortcuts (Enter/Space on Title, Esc/P Pause)
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (blueprintOpen) {
        if (e.code === 'Escape') setBlueprintOpen(false);
        return;
      }
      if (gameState === 'title' && (e.code === 'Enter' || e.code === 'Space')) {
        e.preventDefault();
        setGameState('playing');
      } else if (gameState === 'playing' && (e.code === 'Escape' || e.code === 'KeyP')) {
        e.preventDefault();
        setGameState('paused');
      } else if (gameState === 'paused' && (e.code === 'Escape' || e.code === 'KeyP')) {
        e.preventDefault();
        setGameState('playing');
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [gameState, blueprintOpen]);

  const handleStart = () => {
    (document.activeElement as HTMLElement | null)?.blur?.();
    setGameState('playing');
  };

  const handleWeatherChange = (mode: WeatherMode) => {
    setWeather(mode);
    controllerRef.current?.setWeather(mode);
  };

  const handleHourChange = (nextHour: number) => {
    setHour(nextHour);
    setAutoCycle(false);
    controllerRef.current?.setAutoCycle(false);
    controllerRef.current?.setHour(nextHour);
  };

  const handleAutoCycleChange = (enabled: boolean) => {
    setAutoCycle(enabled);
    controllerRef.current?.setAutoCycle(enabled);
  };

  const handleTeleport = (id: LandmarkId) => {
    setActiveLandmark(id);
    controllerRef.current?.teleportTo(id);
  };

  const handleReset = () => {
    setWeather('clear');
    setHour(10.2);
    setAutoCycle(false);
    setActiveLandmark('vista');
    controllerRef.current?.resetPlayer();
  };

  return (
    <main className="relative w-screen h-screen overflow-hidden bg-[#0e151b]">
      {/* Dedicated WebGL Mount Container */}
      <div ref={mountRef} data-testid="world-canvas" className="w-full h-full" />

      {/* Title Screen */}
      {gameState === 'title' && !blueprintOpen && (
        <TitleOverlay
          onStart={handleStart}
          onOpenBlueprint={() => setBlueprintOpen(true)}
        />
      )}

      {/* Playing Minimal Perimeter HUD */}
      {gameState === 'playing' && (
        <>
          <div className="fixed top-4 left-4 z-20 pointer-events-none">
            <div
              className="px-3.5 py-2 rounded-lg border border-[rgba(226,236,244,0.16)]"
              style={{ background: 'rgba(14, 21, 27, 0.82)' }}
            >
              <div className="text-[11px] uppercase tracking-[0.14em] text-[#9eb0be]">
                {BIOME_LABELS[telemetry.biome]}
              </div>
              <div className="flex items-baseline gap-3 mt-0.5 font-mono-num text-[#f2f5f7]">
                <span className="text-lg font-semibold leading-none">
                  {getElevationScaleLabel(telemetry.y)} m
                </span>
                <span className="text-xs text-[#c7d4de]">
                  {getCompassHeading(telemetry.yaw)}
                </span>
                <span className="text-xs text-[#9eb0be]">
                  {formatGameClock(telemetry.hour)}
                </span>
              </div>
            </div>
          </div>

          <WorldMinimap
            playerX={telemetry.x}
            playerZ={telemetry.z}
            yaw={telemetry.yaw}
            mapData={mapData}
            onTeleport={handleTeleport}
          />

          <TouchControls
            onMove={(x, y, sprint) => controllerRef.current?.setTouchInput(x, y, sprint)}
            onJump={() => controllerRef.current?.triggerJump()}
          />

          <WorldHudDock
            weather={weather}
            hour={autoCycle ? telemetry.hour : hour}
            autoCycle={autoCycle}
            activeLandmark={activeLandmark}
            onWeatherChange={handleWeatherChange}
            onHourChange={handleHourChange}
            onAutoCycleChange={handleAutoCycleChange}
            onTeleport={handleTeleport}
            onOpenBlueprint={() => setBlueprintOpen(true)}
            onPause={() => setGameState('paused')}
            onReset={handleReset}
          />
        </>
      )}

      {/* Pause Modal */}
      {gameState === 'paused' && !blueprintOpen && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="Paused"
          className="fixed inset-0 z-30 flex items-center justify-center p-4"
          style={{ background: 'rgba(8, 12, 16, 0.72)' }}
        >
          <div
            className="w-full max-w-sm p-6 rounded-xl border border-[rgba(226,236,244,0.18)] shadow-2xl"
            style={{ background: '#131c24' }}
          >
            <h2 className="font-display text-2xl font-bold text-[#f2f5f7]">Paused</h2>
            <p className="text-xs text-[#9eb0be] mt-1">
              {BIOME_LABELS[telemetry.biome]} · {getElevationScaleLabel(telemetry.y)} m ASL
            </p>
            <div className="grid grid-cols-2 gap-3 mt-5 text-xs">
              <div className="p-3 rounded-lg bg-[#19242e]">
                <div className="text-[#9eb0be]">Clock</div>
                <div className="font-mono-num text-base font-semibold text-[#f2f5f7] mt-0.5">
                  {formatGameClock(telemetry.hour)}
                </div>
              </div>
              <div className="p-3 rounded-lg bg-[#19242e]">
                <div className="text-[#9eb0be]">Weather</div>
                <div className="text-base font-semibold text-[#f2f5f7] capitalize mt-0.5">
                  {weather}
                </div>
              </div>
            </div>
            <div className="flex flex-col gap-2.5 mt-6">
              <button
                type="button"
                onClick={() => setGameState('playing')}
                className="w-full py-2.5 rounded-lg bg-[#e2a04f] hover:bg-[#ecaf62] text-[#11181e] font-semibold text-sm cursor-pointer"
              >
                Resume
              </button>
              <button
                type="button"
                onClick={() => {
                  handleReset();
                  setGameState('playing');
                }}
                className="w-full py-2.5 rounded-lg bg-[#1e2c38] hover:bg-[#273847] text-[#f2f5f7] font-medium text-sm cursor-pointer"
              >
                Restart Trail
              </button>
              <button
                type="button"
                onClick={() => setBlueprintOpen(true)}
                className="w-full py-2.5 rounded-lg bg-[#1e2c38] hover:bg-[#273847] text-[#a9d5ef] font-medium text-sm cursor-pointer"
              >
                Open Godot Blueprint
              </button>
              <button
                type="button"
                onClick={() => setGameState('title')}
                className="w-full py-2 rounded-lg text-[#9eb0be] hover:text-white text-xs cursor-pointer"
              >
                Return to Title
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Downloadable Godot 4.4 Blueprint & GitHub Workflow Modal */}
      <GodotBlueprintModal
        open={blueprintOpen}
        onClose={() => setBlueprintOpen(false)}
      />
    </main>
  );
}
