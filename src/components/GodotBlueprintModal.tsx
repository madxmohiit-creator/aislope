import React, { useMemo, useState } from 'react';
import JSZip from 'jszip';
import {
  Check,
  Copy,
  Download,
  FileCode2,
  Layers,
  Lightbulb,
  Search,
  X,
} from 'lucide-react';
import {
  ARCHITECTURE_SUGGESTIONS,
  GODOT_PROJECT_FILES,
  GodotProjectFile,
} from '../godot/godotProjectFiles';
import {
  FLORA_REGISTRY,
  MICRO_DETAIL_REGISTRY,
  STONE_REGISTRY,
} from '../world/biomeRegistry';

interface GodotBlueprintModalProps {
  open: boolean;
  onClose: () => void;
}

type ModalTab = 'suggestions' | 'workflow' | 'registries';
type RegistryTab = 'flora' | 'stones' | 'details';

export const GodotBlueprintModal: React.FC<GodotBlueprintModalProps> = ({ open, onClose }) => {
  const [tab, setTab] = useState<ModalTab>('suggestions');
  const [selectedFile, setSelectedFile] = useState<GodotProjectFile>(GODOT_PROJECT_FILES[0]);
  const [copiedPath, setCopiedPath] = useState<string | null>(null);
  const [isZipping, setIsZipping] = useState(false);
  const [registryTab, setRegistryTab] = useState<RegistryTab>('flora');
  const [query, setQuery] = useState('');

  const filteredItems = useMemo(() => {
    const q = query.trim().toLowerCase();
    if (registryTab === 'flora') {
      return FLORA_REGISTRY.filter(
        (item) =>
          !q ||
          item.name.toLowerCase().includes(q) ||
          item.category.toLowerCase().includes(q) ||
          item.biomes.some((b) => b.includes(q)),
      );
    }
    if (registryTab === 'stones') {
      return STONE_REGISTRY.filter(
        (item) =>
          !q ||
          item.name.toLowerCase().includes(q) ||
          item.category.toLowerCase().includes(q) ||
          item.biomes.some((b) => b.includes(q)),
      );
    }
    return MICRO_DETAIL_REGISTRY.filter(
      (item) =>
        !q ||
        item.name.toLowerCase().includes(q) ||
        item.category.toLowerCase().includes(q) ||
        item.biomes.some((b) => b.includes(q)),
    );
  }, [registryTab, query]);

  if (!open) return null;

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(selectedFile.content);
      setCopiedPath(selectedFile.path);
      window.setTimeout(() => setCopiedPath(null), 1800);
    } catch {
      // Clipboard may be unavailable inside restricted iframes
    }
  };

  const handleDownloadZip = async () => {
    setIsZipping(true);
    try {
      const zip = new JSZip();
      for (const file of GODOT_PROJECT_FILES) {
        zip.file(file.path, file.content);
      }
      const blob = await zip.generateAsync({ type: 'blob' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = 'highvale-godot-4.4-project.zip';
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      URL.revokeObjectURL(url);
    } finally {
      setIsZipping(false);
    }
  };

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="Godot 4.4 Blueprint & GitHub Workflow"
      className="fixed inset-0 z-40 flex items-center justify-center p-3 md:p-6"
      style={{ background: 'rgba(8, 12, 16, 0.84)' }}
    >
      <div
        className="w-full max-w-6xl h-[90vh] flex flex-col rounded-xl border border-[rgba(226,236,244,0.18)] overflow-hidden shadow-2xl"
        style={{ background: '#111920' }}
      >
        {/* Header Bar */}
        <div className="flex flex-wrap items-center justify-between gap-4 px-5 py-4 border-b border-[rgba(226,236,244,0.12)]">
          <div>
            <h2 className="font-display text-xl font-bold text-[#f2f5f7] leading-tight">
              Highvale Godot 4.4 Repository Blueprint
            </h2>
            <p className="text-xs text-[#9eb0be] mt-0.5">
              6 km × 6 km world · 1,420 m peaks · 120 flora · 112 stones · 108 minor details · 5-platform GitHub Actions
            </p>
          </div>

          <div className="flex items-center gap-2.5">
            <button
              type="button"
              onClick={handleDownloadZip}
              disabled={isZipping}
              className="inline-flex items-center gap-2 px-4 py-2 bg-[#e2a04f] hover:bg-[#ecaf62] disabled:opacity-60 text-[#11181e] text-xs font-semibold rounded-lg transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              <Download className="w-3.5 h-3.5" />
              {isZipping ? 'Packaging...' : 'Download Godot .zip'}
            </button>
            <button
              type="button"
              onClick={onClose}
              aria-label="Close Blueprint"
              className="w-9 h-9 rounded-lg flex items-center justify-center bg-[rgba(226,236,244,0.06)] hover:bg-[rgba(226,236,244,0.14)] text-[#d7e2ea] transition-colors cursor-pointer"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
        </div>

        {/* Navigation Tabs */}
        <div className="flex items-center gap-1 px-5 pt-3 border-b border-[rgba(226,236,244,0.1)]">
          <button
            type="button"
            onClick={() => setTab('suggestions')}
            className={`inline-flex items-center gap-2 px-4 py-2.5 text-xs font-medium border-b-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
              tab === 'suggestions'
                ? 'border-[#e2a04f] text-[#f2f5f7]'
                : 'border-transparent text-[#9eb0be] hover:text-[#e2ebf2]'
            }`}
          >
            <Lightbulb className="w-3.5 h-3.5" />
            Architecture Suggestions
          </button>
          <button
            type="button"
            onClick={() => setTab('workflow')}
            className={`inline-flex items-center gap-2 px-4 py-2.5 text-xs font-medium border-b-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
              tab === 'workflow'
                ? 'border-[#e2a04f] text-[#f2f5f7]'
                : 'border-transparent text-[#9eb0be] hover:text-[#e2ebf2]'
            }`}
          >
            <FileCode2 className="w-3.5 h-3.5" />
            GitHub Workflow &amp; Code ({GODOT_PROJECT_FILES.length} files)
          </button>
          <button
            type="button"
            onClick={() => setTab('registries')}
            className={`inline-flex items-center gap-2 px-4 py-2.5 text-xs font-medium border-b-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
              tab === 'registries'
                ? 'border-[#e2a04f] text-[#f2f5f7]'
                : 'border-transparent text-[#9eb0be] hover:text-[#e2ebf2]'
            }`}
          >
            <Layers className="w-3.5 h-3.5" />
            Procedural Registries ({FLORA_REGISTRY.length + STONE_REGISTRY.length + MICRO_DETAIL_REGISTRY.length})
          </button>
        </div>

        {/* Body Content */}
        <div className="flex-1 min-h-0 overflow-hidden">
          {tab === 'suggestions' && (
            <div className="h-full overflow-y-auto p-5 md:p-7 space-y-5">
              <div className="max-w-3xl">
                <h3 className="font-display text-lg font-semibold text-[#f2f5f7]">
                  Engineering Recommendations Before Building in GitHub Workflows
                </h3>
                <p className="text-sm text-[#a8bac7] mt-1 leading-relaxed">
                  Building a GTA San Andreas scale map (36 km²) with RDR-scale mountains and 340+ environmental variants requires procedural instancing and offline chunk baking so GitHub Actions runners stay fast and mobile builds stay playable.
                </p>
              </div>

              <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
                {ARCHITECTURE_SUGGESTIONS.map((s) => (
                  <article
                    key={s.title}
                    className="p-5 rounded-lg border border-[rgba(226,236,244,0.1)] flex flex-col justify-between"
                    style={{ background: '#162029' }}
                  >
                    <div>
                      <h4 className="font-display text-base font-semibold text-[#f2f5f7]">
                        {s.title}
                      </h4>
                      <p className="text-xs text-[#e09d6b] mt-2.5 font-medium">Challenge</p>
                      <p className="text-sm text-[#b9c8d4] mt-0.5 leading-relaxed">{s.problem}</p>
                      <p className="text-xs text-[#79bd8f] mt-3 font-medium">Recommended Approach</p>
                      <p className="text-sm text-[#d9e4ec] mt-0.5 leading-relaxed">{s.recommendation}</p>
                    </div>
                    <div className="mt-4 pt-3 border-t border-[rgba(226,236,244,0.08)] text-xs font-mono-num text-[#8dbbd8]">
                      {s.godotTech}
                    </div>
                  </article>
                ))}
              </div>
            </div>
          )}

          {tab === 'workflow' && (
            <div className="h-full flex flex-col md:flex-row">
              {/* File Tree Sidebar */}
              <div className="w-full md:w-72 border-b md:border-b-0 md:border-r border-[rgba(226,236,244,0.1)] overflow-y-auto max-h-48 md:max-h-none p-3 space-y-1 shrink-0">
                {GODOT_PROJECT_FILES.map((file) => {
                  const active = file.path === selectedFile.path;
                  return (
                    <button
                      key={file.path}
                      type="button"
                      onClick={() => setSelectedFile(file)}
                      className={`w-full text-left px-3 py-2 rounded-md text-xs transition-colors cursor-pointer ${
                        active
                          ? 'bg-[rgba(226,160,79,0.18)] text-[#f2f5f7]'
                          : 'text-[#9eb0be] hover:bg-[rgba(226,236,244,0.06)] hover:text-[#f2f5f7]'
                      }`}
                    >
                      <div className="font-mono-num truncate font-medium">{file.path}</div>
                      <div className="text-[11px] text-[#7f93a3] mt-0.5">{file.category}</div>
                    </button>
                  );
                })}
              </div>

              {/* Code Viewer */}
              <div className="flex-1 flex flex-col min-w-0 min-h-0">
                <div className="flex items-start justify-between gap-3 px-4 py-3 border-b border-[rgba(226,236,244,0.1)] bg-[#141e26]">
                  <div className="min-w-0">
                    <div className="font-mono-num text-xs font-semibold text-[#e2a04f] truncate">
                      {selectedFile.path}
                    </div>
                    <p className="text-xs text-[#9eb0be] mt-0.5">{selectedFile.summary}</p>
                  </div>
                  <button
                    type="button"
                    onClick={handleCopy}
                    className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-md bg-[rgba(226,236,244,0.08)] hover:bg-[rgba(226,236,244,0.16)] text-xs text-[#f2f5f7] whitespace-nowrap shrink-0 cursor-pointer"
                  >
                    {copiedPath === selectedFile.path ? (
                      <>
                        <Check className="w-3.5 h-3.5 text-[#79bd8f]" />
                        Copied
                      </>
                    ) : (
                      <>
                        <Copy className="w-3.5 h-3.5" />
                        Copy
                      </>
                    )}
                  </button>
                </div>
                <pre className="flex-1 overflow-auto p-4 text-xs leading-relaxed font-mono-num text-[#d5e0e8] bg-[#0d141a]">
                  <code>{selectedFile.content}</code>
                </pre>
              </div>
            </div>
          )}

          {tab === 'registries' && (
            <div className="h-full flex flex-col p-5 overflow-hidden">
              <div className="flex flex-wrap items-center justify-between gap-3 mb-4">
                <div className="flex items-center gap-1 p-1 rounded-lg bg-[#18232d]">
                  <button
                    type="button"
                    onClick={() => setRegistryTab('flora')}
                    className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                      registryTab === 'flora' ? 'bg-[#e2a04f] text-[#11181e]' : 'text-[#a8bac7] hover:text-white'
                    }`}
                  >
                    Flora ({FLORA_REGISTRY.length})
                  </button>
                  <button
                    type="button"
                    onClick={() => setRegistryTab('stones')}
                    className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                      registryTab === 'stones' ? 'bg-[#e2a04f] text-[#11181e]' : 'text-[#a8bac7] hover:text-white'
                    }`}
                  >
                    Stones ({STONE_REGISTRY.length})
                  </button>
                  <button
                    type="button"
                    onClick={() => setRegistryTab('details')}
                    className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                      registryTab === 'details' ? 'bg-[#e2a04f] text-[#11181e]' : 'text-[#a8bac7] hover:text-white'
                    }`}
                  >
                    Minor Details ({MICRO_DETAIL_REGISTRY.length})
                  </button>
                </div>

                <label className="relative flex items-center">
                  <Search className="w-3.5 h-3.5 text-[#879aa8] absolute left-3 pointer-events-none" />
                  <input
                    type="text"
                    value={query}
                    onChange={(e) => setQuery(e.target.value)}
                    placeholder="Filter by name, type, or biome..."
                    className="pl-8 pr-3 py-1.5 text-xs rounded-lg bg-[#18232d] border border-[rgba(226,236,244,0.12)] text-[#f2f5f7] placeholder-[#788c9b] focus:outline-none focus:border-[#e2a04f] w-64"
                  />
                </label>
              </div>

              <div className="flex-1 overflow-auto border border-[rgba(226,236,244,0.1)] rounded-lg">
                <table className="w-full text-left text-xs border-collapse">
                  <thead className="sticky top-0 bg-[#18232d] text-[#9eb0be]">
                    <tr>
                      <th className="px-4 py-2.5 font-medium">ID</th>
                      <th className="px-4 py-2.5 font-medium">Variant Name</th>
                      <th className="px-4 py-2.5 font-medium">Category</th>
                      <th className="px-4 py-2.5 font-medium">Scale vs. 1.8m Human</th>
                      <th className="px-4 py-2.5 font-medium">Biomes</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[rgba(226,236,244,0.06)]">
                    {filteredItems.map((item) => {
                      const scaleLabel =
                        'heightMinM' in item
                          ? `${item.heightMinM}–${item.heightMaxM} m`
                          : 'scaleMinM' in item
                            ? `${item.scaleMinM}–${item.scaleMaxM} m`
                            : `${item.scaleM} m`;
                      return (
                        <tr key={item.id} className="hover:bg-[rgba(226,236,244,0.04)]">
                          <td className="px-4 py-2 font-mono-num text-[#7e92a1]">{item.id}</td>
                          <td className="px-4 py-2 text-[#eef3f6] font-medium">
                            <span className="inline-flex items-center gap-2">
                              <span
                                className="w-2.5 h-2.5 rounded-sm shrink-0 border border-white/15"
                                style={{ backgroundColor: item.colorHex }}
                              />
                              {item.name}
                            </span>
                          </td>
                          <td className="px-4 py-2 text-[#a8bac7]">{item.category.replace('_', ' ')}</td>
                          <td className="px-4 py-2 font-mono-num text-[#d5e0e8]">{scaleLabel}</td>
                          <td className="px-4 py-2 text-[#8fa3b3]">
                            {item.biomes.map((b) => b.replace('_', ' ')).join(', ')}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
