// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html";
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import topbar from "../vendor/topbar";
// Import Three.js for 3D rendering
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';

// Define our game hook
const GameHook = {
  mounted() {
    console.log("GameHook mounted");
    this.canvas = this.el.querySelector("canvas");
    
    // Initialize Three.js instead of 2D canvas
    this.initThreeJS();
    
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
      
      // Create initial 3D objects
      this.createArena();
      this.updateGameObjects();
    } catch (error) {
      console.error("Error parsing initial game state:", error);
      this.el.phxHookState = { game_state: {}, viewport: {}, blob_id: null };
    }
    
    // Handle mouse movement
    this.canvas.addEventListener("mousemove", (e) => {
      if (!this.controls.enabled) {
        const rect = this.canvas.getBoundingClientRect();
        const x = e.clientX - rect.left;
        const y = e.clientY - rect.top;
        
        // Convert screen coordinates to 3D ray
        this.raycaster.setFromCamera(
          new THREE.Vector2(
            (x / this.canvas.width) * 2 - 1,
            -(y / this.canvas.height) * 2 + 1
          ),
          this.camera
        );
        
        // Check for intersections with the arena sphere
        const intersects = this.raycaster.intersectObject(this.arenaSphere);
        
        if (intersects.length > 0) {
          // Get the intersection point
          const point = intersects[0].point;
          
          // Convert 3D point to latitude/longitude
          const lat = Math.asin(point.y / this.arenaRadius) * (180 / Math.PI);
          const lon = Math.atan2(point.z, point.x) * (180 / Math.PI);
          
          // Get the current blob's position
          const { game_state, blob_id } = this.el.phxHookState;
          if (game_state && game_state.blobs && blob_id && game_state.blobs[blob_id]) {
            const blob = game_state.blobs[blob_id];
            
            // Calculate angular displacement
            let dLat = lat - blob.latitude;
            let dLon = lon - blob.longitude;
            
            // Handle longitude wrap-around
            if (dLon > 180) dLon -= 360;
            if (dLon < -180) dLon += 360;
            
            // Calculate magnitude
            const magnitude = Math.sqrt(dLat * dLat + dLon * dLon);
            
            // Normalize the vector
            if (magnitude > 0) {
              dLat = dLat / magnitude;
              dLon = dLon / magnitude;
            }
            
            // Send the angular direction to the server
            this.pushEvent("update_direction", { x: dLat, y: dLon });
          }
          
          // Store the target for visualization
          this.targetPoint = point;
        }
      }
    });
    
    // Add keyboard controls
    window.addEventListener('keydown', (e) => {
      if (e.key === 'c' || e.key === 'C') {
        // Toggle between game control and camera control modes
        this.controls.enabled = !this.controls.enabled;
        console.log(`Camera controls ${this.controls.enabled ? 'enabled' : 'disabled'}`);
      }
    });
    
    // Start the animation loop
    this.animate();
  },
  
  // Initialize Three.js scene, camera, and renderer
  initThreeJS() {
    // Create scene
    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0x87CEEB); // Sky blue background
    
    // Add fog to indicate depth
    this.scene.fog = new THREE.FogExp2(0x87CEEB, 0.00025);
    
    // Create camera
    this.camera = new THREE.PerspectiveCamera(
      90, // Wider field of view to fill the screen
      this.canvas.width / this.canvas.height, // Aspect ratio
      0.1, // Near clipping plane
      10000 // Far clipping plane
    );
    this.camera.position.set(0, 0, 3000); // Position camera
    this.camera.lookAt(0, 0, 0); // Look at center
    
    // Create renderer
    this.renderer = new THREE.WebGLRenderer({
      canvas: this.canvas,
      antialias: true
    });
    this.renderer.setSize(this.canvas.width, this.canvas.height);
    
    // Add lights
    const ambientLight = new THREE.AmbientLight(0xffffff, 0.5);
    this.scene.add(ambientLight);
    
    const directionalLight = new THREE.DirectionalLight(0xffffff, 0.8);
    directionalLight.position.set(1000, 1000, 1000);
    this.scene.add(directionalLight);
    
    // Add orbit controls for camera manipulation
    this.controls = new OrbitControls(this.camera, this.renderer.domElement);
    this.controls.enableDamping = true;
    this.controls.dampingFactor = 0.05;
    this.controls.enabled = false; // Start with game controls, not camera controls
    
    // Set up raycaster for mouse interaction
    this.raycaster = new THREE.Raycaster();
    
    // Store arena radius - slightly smaller than viewport radius
    this.arenaRadius = 1900;
    
    // Create object containers
    this.blobObjects = new Map(); // Map of blob ID to THREE.Object3D
    this.foodObjects = new Map(); // Map of food ID to THREE.Object3D
    
    // Target point for direction indicator
    this.targetPoint = null;
    
    // Create a group for all game objects
    this.gameGroup = new THREE.Group();
    this.scene.add(this.gameGroup);
  },
  
  // Create the arena sphere
  createArena() {
    // Create a transparent sphere for the arena (not wireframe)
    const geometry = new THREE.SphereGeometry(this.arenaRadius, 64, 32);
    const material = new THREE.MeshBasicMaterial({
      color: 0x444444,
      transparent: true,
      opacity: 0.1,
      wireframe: false
    });
    this.arenaSphere = new THREE.Mesh(geometry, material);
    this.gameGroup.add(this.arenaSphere);
    
    // Add latitude/longitude grid
    this.addLatLonGrid();
  },
  
  // Add latitude and longitude grid lines
  addLatLonGrid() {
    const gridMaterial = new THREE.LineBasicMaterial({ color: 0x888888, transparent: true, opacity: 0.4 });
    
    // Add longitude lines (vertical circles)
    for (let lon = -180; lon < 180; lon += 15) {
      const points = [];
      const lonRad = (lon * Math.PI) / 180;
      
      for (let lat = -90; lat <= 90; lat += 1) {
        const latRad = (lat * Math.PI) / 180;
        const x = this.arenaRadius * Math.cos(latRad) * Math.cos(lonRad);
        const y = this.arenaRadius * Math.sin(latRad);
        const z = this.arenaRadius * Math.cos(latRad) * Math.sin(lonRad);
        points.push(new THREE.Vector3(x, y, z));
      }
      
      const geometry = new THREE.BufferGeometry().setFromPoints(points);
      const line = new THREE.Line(geometry, gridMaterial);
      this.gameGroup.add(line);
    }
    
    // Add latitude lines (horizontal circles)
    for (let lat = -75; lat <= 75; lat += 15) {
      const points = [];
      const latRad = (lat * Math.PI) / 180;
      
      for (let lon = -180; lon <= 180; lon += 1) {
        const lonRad = (lon * Math.PI) / 180;
        const x = this.arenaRadius * Math.cos(latRad) * Math.cos(lonRad);
        const y = this.arenaRadius * Math.sin(latRad);
        const z = this.arenaRadius * Math.cos(latRad) * Math.sin(lonRad);
        points.push(new THREE.Vector3(x, y, z));
      }
      
      const geometry = new THREE.BufferGeometry().setFromPoints(points);
      const line = new THREE.Line(geometry, gridMaterial);
      this.gameGroup.add(line);
    }
    
    // Add equator with different color
    const equatorPoints = [];
    for (let lon = -180; lon <= 180; lon += 2) {
      const lonRad = (lon * Math.PI) / 180;
      const x = this.arenaRadius * Math.cos(lonRad);
      const y = 0;
      const z = this.arenaRadius * Math.sin(lonRad);
      equatorPoints.push(new THREE.Vector3(x, y, z));
    }
    
    const equatorGeometry = new THREE.BufferGeometry().setFromPoints(equatorPoints);
    const equatorMaterial = new THREE.LineBasicMaterial({ color: 0x0088ff, transparent: true, opacity: 0.5 });
    const equator = new THREE.Line(equatorGeometry, equatorMaterial);
    this.gameGroup.add(equator);
    
    // Add prime meridian with different color
    const meridianPoints = [];
    for (let lat = -90; lat <= 90; lat += 2) {
      const latRad = (lat * Math.PI) / 180;
      const x = this.arenaRadius * Math.cos(latRad);
      const y = this.arenaRadius * Math.sin(latRad);
      const z = 0;
      meridianPoints.push(new THREE.Vector3(x, y, z));
    }
    
    const meridianGeometry = new THREE.BufferGeometry().setFromPoints(meridianPoints);
    const meridianMaterial = new THREE.LineBasicMaterial({ color: 0xff8800, transparent: true, opacity: 0.5 });
    const meridian = new THREE.Line(meridianGeometry, meridianMaterial);
    this.gameGroup.add(meridian);
  },
  
  // Convert latitude and longitude to 3D position
  latLonToPosition(latitude, longitude) {
    const latRad = (latitude * Math.PI) / 180;
    const lonRad = (longitude * Math.PI) / 180;
    
    const x = this.arenaRadius * Math.cos(latRad) * Math.cos(lonRad);
    const y = this.arenaRadius * Math.sin(latRad);
    const z = this.arenaRadius * Math.cos(latRad) * Math.sin(lonRad);
    
    return new THREE.Vector3(x, y, z);
  },
  
  // Update all game objects based on current game state
  updateGameObjects() {
    const { game_state, blob_id } = this.el.phxHookState;
    if (!game_state) return;
    
    // Update blobs
    this.updateBlobs(game_state.blobs, blob_id);
    
    // Update food
    this.updateFood(game_state.food);
    
    // Update camera position to follow player blob
    this.updateCameraPosition(blob_id);
  },
  
  // Update blob objects
  updateBlobs(blobs, playerBlobId) {
    if (!blobs) return;
    
    // Track existing blob IDs to remove any that are no longer present
    const currentBlobIds = new Set();
    
    // Update or create blobs
    Object.entries(blobs).forEach(([id, blob]) => {
      currentBlobIds.add(id);
      
      const isPlayer = id === playerBlobId;
      const position = this.latLonToPosition(blob.latitude, blob.longitude);
      
      if (this.blobObjects.has(id)) {
        // Update existing blob
        const blobObject = this.blobObjects.get(id);
        blobObject.position.copy(position);
        
        // Update size
        blobObject.scale.set(blob.size/30, blob.size/30, blob.size/30);
        
        // Update direction indicator for player blob
        if (isPlayer && blob.direction) {
          this.updateDirectionIndicator(blob, position);
        }
      } else {
        // Create new blob
        const blobObject = this.createBlobObject(blob, isPlayer);
        blobObject.position.copy(position);
        this.gameGroup.add(blobObject);
        this.blobObjects.set(id, blobObject);
      }
    });
    
    // Remove blobs that no longer exist
    this.blobObjects.forEach((blobObject, id) => {
      if (!currentBlobIds.has(id)) {
        this.gameGroup.remove(blobObject);
        this.blobObjects.delete(id);
      }
    });
  },
  
  // Create a 3D object for a blob
  createBlobObject(blob, isPlayer) {
    const geometry = new THREE.SphereGeometry(30, 32, 16);
    
    // Parse the color
    let color = 0xff0000; // Default red
    if (blob.color && blob.color.startsWith('#')) {
      color = parseInt(blob.color.substring(1), 16);
    }
    
    const material = new THREE.MeshPhongMaterial({
      color: color,
      shininess: 30,
      transparent: isPlayer,
      opacity: isPlayer ? 0.9 : 1.0
    });
    
    const blobObject = new THREE.Mesh(geometry, material);
    
    // Scale based on blob size
    blobObject.scale.set(blob.size/30, blob.size/30, blob.size/30);
    
    // Add highlight for player blob
    if (isPlayer) {
      const glowMaterial = new THREE.MeshBasicMaterial({
        color: 0xffffff,
        transparent: true,
        opacity: 0.3
      });
      const glowSphere = new THREE.Mesh(
        new THREE.SphereGeometry(32, 32, 16),
        glowMaterial
      );
      blobObject.add(glowSphere);
      
      // Add direction indicator
      const directionIndicator = new THREE.Group();
      blobObject.add(directionIndicator);
      blobObject.directionIndicator = directionIndicator;
    }
    
    return blobObject;
  },
  
  // Update direction indicator for player blob
  updateDirectionIndicator(blob, position) {
    const blobObject = this.blobObjects.get(blob.id);
    if (!blobObject || !blobObject.directionIndicator) return;
    
    // Clear previous indicator
    while (blobObject.directionIndicator.children.length > 0) {
      blobObject.directionIndicator.remove(blobObject.directionIndicator.children[0]);
    }
    
    // Get direction vector
    const [dLat, dLon] = blob.direction;
    
    // Calculate tangent vector on sphere
    const latRad = (blob.latitude * Math.PI) / 180;
    const lonRad = (blob.longitude * Math.PI) / 180;
    
    // Calculate basis vectors for longitude (X) and latitude (Y) directions
    // Longitude direction (East-West) - moving right increases longitude
    const tangentLon = new THREE.Vector3(
      -Math.sin(lonRad),
      0,
      Math.cos(lonRad)
    );
    
    // Latitude direction (North-South) - moving up increases latitude
    const tangentLat = new THREE.Vector3(
      Math.cos(latRad) * Math.cos(lonRad),
      Math.sin(latRad),
      Math.cos(latRad) * Math.sin(lonRad)
    );
    
    // Combine to get direction in 3D space
    // Map x to longitude (dLon) and y to latitude (dLat)
    // Consistent with our update_direction event mapping
    const direction = new THREE.Vector3()
      .addScaledVector(tangentLat, dLon)  // Use latitude vector for longitude movement
      .addScaledVector(tangentLon, dLat)  // Use longitude vector for latitude movement
      .normalize();
    
    // Create arrow
    const arrowLength = blob.size * 1.5;
    const arrowHelper = new THREE.ArrowHelper(
      direction,
      new THREE.Vector3(0, 0, 0),
      arrowLength,
      0xffff00,
      arrowLength * 0.2,
      arrowLength * 0.1
    );
    
    blobObject.directionIndicator.add(arrowHelper);
    
    // Add target indicator if we have a target point
    if (this.targetPoint) {
      const targetMaterial = new THREE.MeshBasicMaterial({
        color: 0xffff00,
        transparent: true,
        opacity: 0.5
      });
      
      const targetSphere = new THREE.Mesh(
        new THREE.SphereGeometry(10, 16, 8),
        targetMaterial
      );
      
      targetSphere.position.copy(this.targetPoint);
      this.scene.add(targetSphere);
      
      // Remove after a short delay
      setTimeout(() => {
        this.scene.remove(targetSphere);
        this.targetPoint = null;
      }, 500);
    }
  },
  
  // Update food objects
  updateFood(food) {
    if (!food) return;
    
    // Track existing food IDs to remove any that are no longer present
    const currentFoodIds = new Set();
    
    // Update or create food
    Object.entries(food).forEach(([id, foodItem]) => {
      currentFoodIds.add(id);
      
      const position = this.latLonToPosition(foodItem.latitude, foodItem.longitude);
      
      if (this.foodObjects.has(id)) {
        // Update existing food
        const foodObject = this.foodObjects.get(id);
        foodObject.position.copy(position);
      } else {
        // Create new food
        const foodObject = this.createFoodObject(foodItem);
        foodObject.position.copy(position);
        this.gameGroup.add(foodObject);
        this.foodObjects.set(id, foodObject);
      }
    });
    
    // Remove food that no longer exists
    this.foodObjects.forEach((foodObject, id) => {
      if (!currentFoodIds.has(id)) {
        this.gameGroup.remove(foodObject);
        this.foodObjects.delete(id);
      }
    });
  },
  
  // Create a 3D object for food
  createFoodObject(food) {
    const geometry = new THREE.SphereGeometry(food.size, 16, 8);
    
    // Parse the color
    let color = 0x00ff00; // Default green
    if (food.color && food.color.startsWith('#')) {
      color = parseInt(food.color.substring(1), 16);
    }
    
    const material = new THREE.MeshPhongMaterial({
      color: color,
      shininess: 50,
      emissive: color,
      emissiveIntensity: 0.2
    });
    
    return new THREE.Mesh(geometry, material);
  },
  
  // Update camera position to follow player blob
  updateCameraPosition(playerBlobId) {
    if (!playerBlobId || !this.blobObjects.has(playerBlobId) || this.controls.enabled) {
      return;
    }
    
    const playerBlob = this.blobObjects.get(playerBlobId);
    const playerPos = playerBlob.position.clone();
    
    // Calculate camera position
    // Position the camera directly above the player blob, looking straight down
    const playerNormal = playerPos.clone().normalize();
    
    // Calculate distance to make the sphere fill the screen
    // Use a smaller distance to make the sphere appear larger
    const distance = this.arenaRadius * 0.5;
    
    // Position camera along the normal vector (directly above the player)
    const cameraPos = playerPos.clone().add(playerNormal.multiplyScalar(distance));
    
    // Smoothly move camera to new position
    this.camera.position.lerp(cameraPos, 0.1);
    
    // Look directly at the player blob
    this.camera.lookAt(playerPos);
  },
  
  // Animation loop
  animate() {
    requestAnimationFrame(() => this.animate());
    
    // Update controls
    if (this.controls.enabled) {
      this.controls.update();
    }
    
    // Update game objects from latest state
    this.updateGameObjects();
    
    // Render the scene
    this.renderer.render(this.scene, this.camera);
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
