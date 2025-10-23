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
      
      // Send the mouse position to the server
      // The server will calculate the direction vector using the Camera module
      this.pushEvent("mousemove", { offsetX: x, offsetY: y });
      
      // Draw direction indicator (for visual feedback)
      this.drawDirectionIndicator(x, y);
    });
    
    // Store last mouse position for direction indicator
    this.lastMouseX = this.canvas.width / 2;
    this.lastMouseY = this.canvas.height / 2;
    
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
    
    // Calculate screen coordinates
    const screen_x = (x - center_x) + width / 2;
    const screen_y = (y - center_y) + height / 2;
    
    // Check if entity is visible on screen
    return screen_x + radius >= 0 && 
           screen_x - radius <= width &&
           screen_y + radius >= 0 && 
           screen_y - radius <= height;
  },
  
  // Helper function to convert game coordinates to screen coordinates
  toScreenCoords(x, y, viewport) {
    // Convert world coordinates to screen coordinates
    // This matches the Camera.world_to_screen/3 function in Elixir
    const screen_x = (x - viewport.center_x) + viewport.width / 2;
    const screen_y = (y - viewport.center_y) + viewport.height / 2;
    return { x: screen_x, y: screen_y };
  },
  
  // Helper function to draw a blob
  drawBlob(blob, viewport, isPlayer = false) {
    const { x, y, radius, color, direction } = blob;
    
    // For the player's blob, always draw it at the center of the screen
    let screenX, screenY;
    if (isPlayer) {
      screenX = this.canvas.width / 2;
      screenY = this.canvas.height / 2;
      
      // Log player position for debugging
      console.log(`Player blob at world coordinates: (${x}, ${y})`);
      console.log(`Player blob drawn at screen coordinates: (${screenX}, ${screenY})`);
      console.log(`Viewport center: (${viewport.center_x}, ${viewport.center_y})`);
    } else {
      // For other blobs, use the viewport transformation
      const screenPos = this.toScreenCoords(x, y, viewport);
      screenX = screenPos.x;
      screenY = screenPos.y;
    }
    
    this.ctx.beginPath();
    this.ctx.arc(screenX, screenY, radius, 0, Math.PI * 2);
    this.ctx.fillStyle = color || "#FF0000";
    this.ctx.fill();
    
    if (isPlayer) {
      // Add a highlight for the player's blob
      this.ctx.strokeStyle = '#FFFFFF';
      this.ctx.lineWidth = 2;
      this.ctx.stroke();
      
      // Draw direction vector if available
      if (direction) {
        const [dx, dy] = direction;
        this.drawDirectionVector(screenX, screenY, dx, dy, radius);
      }
    }
  },
  
  // Draw a line showing the blob's current direction
  drawDirectionVector(x, y, dx, dy, radius) {
    const lineLength = radius * 1.5;
    const endX = x + dx * lineLength;
    const endY = y + dy * lineLength;
    
    this.ctx.beginPath();
    this.ctx.moveTo(x, y);
    this.ctx.lineTo(endX, endY);
    this.ctx.strokeStyle = '#FFFF00';
    this.ctx.lineWidth = 2;
    this.ctx.stroke();
    
    // Draw arrowhead
    const arrowSize = 5;
    const angle = Math.atan2(dy, dx);
    
    this.ctx.beginPath();
    this.ctx.moveTo(endX, endY);
    this.ctx.lineTo(
      endX - arrowSize * Math.cos(angle - Math.PI/6),
      endY - arrowSize * Math.sin(angle - Math.PI/6)
    );
    this.ctx.lineTo(
      endX - arrowSize * Math.cos(angle + Math.PI/6),
      endY - arrowSize * Math.sin(angle + Math.PI/6)
    );
    this.ctx.closePath();
    this.ctx.fillStyle = '#FFFF00';
    this.ctx.fill();
  },
  
  // Draw a line from player to mouse position
  drawDirectionIndicator(mouseX, mouseY) {
    // Store last mouse position
    this.lastMouseX = mouseX;
    this.lastMouseY = mouseY;
    
    // Always draw the player at the center of the screen
    const centerX = this.canvas.width / 2;
    const centerY = this.canvas.height / 2;
    
    // Calculate direction
    const dx = mouseX - centerX;
    const dy = mouseY - centerY;
    const distance = Math.sqrt(dx * dx + dy * dy);
    
    // Only draw if mouse is far enough from player
    if (distance < 10) return;
    
    // Draw a dashed line from player to mouse
    this.ctx.setLineDash([5, 3]);
    this.ctx.beginPath();
    this.ctx.moveTo(centerX, centerY);
    this.ctx.lineTo(mouseX, mouseY);
    this.ctx.strokeStyle = 'rgba(255, 255, 0, 0.5)';
    this.ctx.lineWidth = 1;
    this.ctx.stroke();
    this.ctx.setLineDash([]);
  },
  
  // Helper function to draw the arena boundary
  drawArenaBoundary(arenaRadius, viewport) {
    // Calculate the arena boundary in screen coordinates
    const center = this.toScreenCoords(0, 0, viewport);
    
    // Draw the arena boundary circle
    this.ctx.beginPath();
    this.ctx.arc(center.x, center.y, arenaRadius, 0, Math.PI * 2);
    this.ctx.strokeStyle = '#333333';
    this.ctx.lineWidth = 3;
    this.ctx.stroke();
    
    // Create a clipping path for the arena circle to ensure grid stays inside
    this.ctx.save();
    this.ctx.beginPath();
    this.ctx.arc(center.x, center.y, arenaRadius, 0, Math.PI * 2);
    this.ctx.clip();
    
    // Draw a grid for reference (only inside the arena)
    const gridSize = 100;
    const gridExtent = arenaRadius;  // Changed from arenaRadius + gridSize
    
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
    
    // Draw coordinate axes for reference
    this.ctx.strokeStyle = '#FF0000';
    this.ctx.lineWidth = 2;
    
    // X-axis
    const xStart = this.toScreenCoords(-gridExtent, 0, viewport);
    const xEnd = this.toScreenCoords(gridExtent, 0, viewport);
    this.ctx.beginPath();
    this.ctx.moveTo(xStart.x, xStart.y);
    this.ctx.lineTo(xEnd.x, xEnd.y);
    this.ctx.stroke();
    
    // Y-axis
    const yStart = this.toScreenCoords(0, -gridExtent, viewport);
    const yEnd = this.toScreenCoords(0, gridExtent, viewport);
    this.ctx.beginPath();
    this.ctx.moveTo(yStart.x, yStart.y);
    this.ctx.lineTo(yEnd.x, yEnd.y);
    this.ctx.stroke();
    
    // Draw origin point
    this.ctx.fillStyle = '#FF0000';
    this.ctx.beginPath();
    this.ctx.arc(center.x, center.y, 5, 0, Math.PI * 2);
    this.ctx.fill();
    
    // Restore the context (remove clipping)
    this.ctx.restore();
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
      
      // If we have a last mouse position, redraw the direction indicator
      if (this.lastMouseX && this.lastMouseY) {
        this.drawDirectionIndicator(this.lastMouseX, this.lastMouseY);
      }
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
