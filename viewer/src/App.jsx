import { useCallback, useEffect, useState } from 'react';
import { parseRecording } from './recording.js';
import Player from './Player.jsx';

export default function App() {
  const [loaded, setLoaded] = useState(null);
  const [error, setError] = useState(null);
  const [dragging, setDragging] = useState(false);

  const open = useCallback(async (file) => {
    if (!file) return;
    try {
      const recording = parseRecording(await file.text());
      setLoaded((previous) => ({
        recording, name: file.name, key: (previous?.key ?? 0) + 1,
      }));
      setError(null);
    } catch (e) {
      setError(`Could not open ${file.name}. ${e.message}`);
    }
  }, []);

  useEffect(() => {
    const over = (event) => {
      event.preventDefault();
      setDragging(true);
    };
    const leave = (event) => {
      if (event.relatedTarget === null) setDragging(false);
    };
    const drop = (event) => {
      event.preventDefault();
      setDragging(false);
      open(event.dataTransfer.files[0]);
    };
    window.addEventListener('dragover', over);
    window.addEventListener('dragleave', leave);
    window.addEventListener('drop', drop);
    return () => {
      window.removeEventListener('dragover', over);
      window.removeEventListener('dragleave', leave);
      window.removeEventListener('drop', drop);
    };
  }, [open]);

  return (
    <>
      {loaded ? (
        <Player key={loaded.key} recording={loaded.recording} name={loaded.name} />
      ) : (
        <main className="welcome">
          <h1>Flock viewer</h1>
          <p>Drop a JSON file from flock-driver here.</p>
          <label className="button">
            Choose a file
            <input
              type="file"
              accept=".json,application/json"
              onChange={(event) => open(event.target.files[0])}
            />
          </label>
        </main>
      )}
      {error && (
        <div className="error" role="alert">
          {error}
          <button onClick={() => setError(null)}>Dismiss</button>
        </div>
      )}
      {dragging && <div className="drop-hint">Drop to open</div>}
    </>
  );
}
