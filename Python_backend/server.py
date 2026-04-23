import tkinter as tk
import threading
import socket
import pyaudio

class AudioServerApp:
    def __init__(self, root):
        self.root = root
        self.root.title("Mic Receiver")
        
        # A flag to control our background loop
        self.is_running = False 

        # --- UI Elements ---
        self.status_label = tk.Label(root, text="Server Stopped", fg="red")
        self.status_label.pack(pady=10)

        self.start_button = tk.Button(root, text="Start Server", command=self.start_server)
        self.start_button.pack(pady=5)

        self.stop_button = tk.Button(root, text="Stop Server", command=self.stop_server, state=tk.DISABLED)
        self.stop_button.pack(pady=5)

    def start_server(self):
        """Triggered when the Start button is clicked."""
        self.is_running = True
        self.status_label.config(text="Waiting for phone...", fg="orange")
        self.start_button.config(state=tk.DISABLED)
        self.stop_button.config(state=tk.NORMAL)

        # ⚠️ THE CRITICAL STEP: Spawn a new thread for the network loop
        # We pass 'daemon=True' so the thread dies if you close the Tkinter window
        self.server_thread = threading.Thread(target=self.audio_server_loop, daemon=True)
        self.server_thread.start()

    def stop_server(self):
        """Triggered when the Stop button is clicked."""
        self.is_running = False # This will break the infinite loop in the background thread
        self.status_label.config(text="Server Stopped", fg="red")
        self.start_button.config(state=tk.NORMAL)
        self.stop_button.config(state=tk.DISABLED)

    def audio_server_loop(self):
        # --- 1. Initialize PyAudio ---
        p = pyaudio.PyAudio()
        stream = p.open(format=pyaudio.paInt16,
                        channels=1,
                        rate=44100,
                        output=True) # Output=True means we are playing sound

        # --- 2. Initialize TCP Socket ---
        server_socket = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        
        # This line prevents the "Port already in use" error if you restart the app quickly
        server_socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1) 
        
        # Bind to all network interfaces on port 5000
        server_socket.bind(('0.0.0.0', 5000)) 
        server_socket.listen(1) # Listen for exactly 1 connection

        try:
            # The thread pauses here until the phone connects!
            print("Server listening on port 5000...")
            conn, addr = server_socket.accept()
            print(f"Connection established with: {addr}")

            # --- 3. The Continuous Receive Loop ---
            while self.is_running:
                # Pull 2048 bytes from the network buffer
                data = conn.recv(2048) 
                
                # If data is empty, the phone disconnected or the network dropped
                if not data:
                    print("Client disconnected.")
                    break 
                
                # --- 4. Play the Audio ---
                # Shove those raw bytes directly into the virtual speaker
                stream.write(data)

        except Exception as e:
            print(f"Connection error: {e}")
            
        finally:
            # --- 5. Clean up resources when stopped ---
            print("Cleaning up resources...")
            stream.stop_stream()
            stream.close()
            p.terminate()
            if 'conn' in locals():
                conn.close()
            server_socket.close()
            
            # Reset UI state (safely using after() to talk back to the main thread)
            self.root.after(0, self.stop_server)

if __name__ == "__main__":
    root = tk.Tk()
    root.geometry("300x150")
    app = AudioServerApp(root)
    root.mainloop()