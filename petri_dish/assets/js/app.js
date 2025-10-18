// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html";
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import topbar from "../vendor/topbar";

// Define our game hook
const GameHook = {
  mounted() {
    console.log("GameHook mounted");
    this.canvas = this.el.querySelector("canvas");
    this.ctx = this.canvas.getContext("2d");
    
    // Initialize hook state
    try {
      const gameState = JSON.parse(this.el.dataset.game_state || "{}");
      const viewport = JSON.parse(this.el.dataset.viewport || "{}");
      const blobId = this.el.dataset.blob_id;
      
      this.el.phxHookState = {
        game_state: gameState,
        viewport: viewport,
        blob_id: blobId
      };
      
      console.log("GameHook initialized with state:", this.el.phxHookState);
    } catch (error) {
      console.error("Error parsing initial game state:", error);
      this.el.phxHookState = { game_state: {}, viewport: {}, blob_id: null };
    }
    
    // Handle mouse movement
    this.canvas.addEventListener("mousemove", (e) => {
      const rect = this.canvas.getBoundingClientRect();
      const x = e.clientX - rect.left;
      const y = e.clientY - rect.top;
      
      // Calculate direction vector from center of canvas
      const centerX = this.canvas.width / 2;
      const centerY = this.canvas.height / 2;
      
      // Calculate direction vector (normalized)
      const dx = x - centerX;
      const dy = y - centerY;
      const length = Math.sqrt(dx * dx + dy * dy);
      
      // Only update if the mouse is far enough from center to determine a direction
      if (length > 10) {
        const dirX = dx / length;
        const dirY = dy / length;
        
        // Send the direction to the server
        this.pushEvent("update_direction", { x: dirX, y: dirY });
      }
    });
    
    // Game rendering loop
    const renderGame = () => {
      // Clear the canvas
      this.ctx.clearRect(0, 0, this.canvas.width, this.canvas.height);
      
      // Get game state from LiveView assigns
      const gameState = this.el.phxHookState;
      
      if (!gameState || !gameState.game_state) {
        requestAnimationFrame(renderGame);
        return;
      }
      
      const { game_state, viewport, blob_id } = gameState;
      
      // Draw arena boundary
      this.drawArenaBoundary(game_state.arena_radius, viewport);
      
      // Draw food
      Object.values(game_state.food).forEach(food => {
        if (this.isVisible(food, viewport)) {
          this.drawBlob(food, viewport);
        }
      });
      
      // Draw blobs
      Object.entries(game_state.blobs).forEach(([id, blob]) => {
        if (this.isVisible(blob, viewport)) {
          // Highlight player's blob
          const isPlayer = id === blob_id;
          this.drawBlob(blob, viewport, isPlayer);
        }
      });
      
      // Continue the rendering loop
      requestAnimationFrame(renderGame);
    };
    
    // Start the rendering loop
    renderGame();
  },
  
  // Helper function to check if an entity is visible in the viewport
  isVisible(entity, viewport) {
    const { x, y, radius } = entity;
    const { center_x, center_y, width, height } = viewport;
    
    const screen_x = (x - center_x) + width / 2;
    const screen_y = (y - center_y) + height / 2;
    
    return screen_x + radius >= 0 && 
           screen_x - radius <= width &&
           screen_y + radius >= 0 && 
           screen_y - radius <= height;
  },
  
  // Helper function to convert game coordinates to screen coordinates
  toScreenCoords(x, y, viewport) {
    const screen_x = (x - viewport.center_x) + viewport.width / 2;
    const screen_y = (y - viewport.center_y) + viewport.height / 2;
    return { x: screen_x, y: screen_y };
  },
  
  // Helper function to draw a blob
  drawBlob(blob, viewport, isPlayer = false) {
    const { x, y, radius, color } = blob;
    const screenPos = this.toScreenCoords(x, y, viewport);
    
    this.ctx.beginPath();
    this.ctx.arc(screenPos.x, screenPos.y, radius, 0, Math.PI * 2);
    this.ctx.fillStyle = color || "#FF0000";
    this.ctx.fill();
    
    if (isPlayer) {
      // Add a highlight for the player's blob
      this.ctx.strokeStyle = '#FFFFFF';
      this.ctx.lineWidth = 2;
      this.ctx.stroke();
    }
  },
  
  // Helper function to draw the arena boundary
  drawArenaBoundary(arenaRadius, viewport) {
    // Calculate the arena boundary in screen coordinates
    const center = this.toScreenCoords(0, 0, viewport);
    
    // Draw the arena boundary
    this.ctx.beginPath();
    this.ctx.arc(center.x, center.y, arenaRadius, 0, Math.PI * 2);
    this.ctx.strokeStyle = '#333333';
    this.ctx.lineWidth = 3;
    this.ctx.stroke();
    
    // Draw a grid for reference
    const gridSize = 100;
    const gridExtent = arenaRadius + gridSize;
    
    this.ctx.strokeStyle = '#222222';
    this.ctx.lineWidth = 1;
    
    // Draw vertical grid lines
    for (let x = -gridExtent; x <= gridExtent; x += gridSize) {
      const start = this.toScreenCoords(x, -gridExtent, viewport);
      const end = this.toScreenCoords(x, gridExtent, viewport);
      
      this.ctx.beginPath();
      this.ctx.moveTo(start.x, start.y);
      this.ctx.lineTo(end.x, end.y);
      this.ctx.stroke();
    }
    
    // Draw horizontal grid lines
    for (let y = -gridExtent; y <= gridExtent; y += gridSize) {
      const start = this.toScreenCoords(-gridExtent, y, viewport);
      const end = this.toScreenCoords(gridExtent, y, viewport);
      
      this.ctx.beginPath();
      this.ctx.moveTo(start.x, start.y);
      this.ctx.lineTo(end.x, end.y);
      this.ctx.stroke();
    }
  },
  
  updated() {
    // Update hook state when LiveView pushes new data
    try {
      const gameState = JSON.parse(this.el.dataset.game_state || "{}");
      const viewport = JSON.parse(this.el.dataset.viewport || "{}");
      const blobId = this.el.dataset.blob_id;
      
      this.el.phxHookState = {
        game_state: gameState,
        viewport: viewport,
        blob_id: blobId
      };
      
      console.log("GameHook updated with state:", this.el.phxHookState);
    } catch (error) {
      console.error("Error parsing game state:", error);
    }
  }
};

let csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content");
let liveSocket = new LiveSocket("/live", Socket, {
  params: { _csrf_token: csrfToken },
  hooks: { GameHook }
});

// Show progress bar on live navigation and form submits
topbar.config({ barColors: { 0: "#29d" }, shadowColor: "rgba(0, 0, 0, .3)" });
window.addEventListener("phx:page-loading-start", info => topbar.show());
window.addEventListener("phx:page-loading-stop", info => topbar.hide());

// connect if there are any LiveViews on the page
liveSocket.connect();

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;
