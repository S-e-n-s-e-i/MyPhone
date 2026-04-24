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

    def get_vb_cable_index(self, p):
        """Scans system audio devices and returns the index for VB-Cable Input."""
        for i in range(p.get_device_count()):
            info = p.get_device_info_by_index(i)
            
            # We need "CABLE Input" AND it must be capable of receiving audio (maxOutputChannels > 0)
            if "CABLE Input" in info["name"] and info["maxOutputChannels"] > 0:
                api_info = p.get_host_api_info_by_index(info["hostApi"])
                print(f"Auto-selected VB-Cable at Index: {i} (Using API: {api_info['name']})")
                return i
                
        print("ERROR: VB-Cable not found. Ensure it is installed and enabled.")
        return None

    def audio_server_loop(self):
        p = pyaudio.PyAudio()
        
        # 1. Automatically find the index
        cable_index = self.get_vb_cable_index(p)
        
        if cable_index is None:
            self.root.after(0, self.stop_server) # Stop the UI safely
            p.terminate()
            return

        # 2. Use the dynamically found index
        stream = p.open(format=pyaudio.paInt16,
                        channels=1,
                        rate=44100,
                        output=True,
                        output_device_index=cable_index) 

        server_socket = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        server_socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1) 
        server_socket.bind(('0.0.0.0', 5000)) 
        server_socket.listen(1) 

        try:
            print("Server listening on port 5000...")
            conn, addr = server_socket.accept()
            print(f"Connection established with: {addr}")

            while self.is_running:
                data = conn.recv(2048) 
                if not data:
                    print("Client disconnected.")
                    break 
                stream.write(data)

        except Exception as e:
            print(f"Connection error: {e}")
            
        finally:
            print("Cleaning up resources...")
            stream.stop_stream()
            stream.close()
            p.terminate()
            if 'conn' in locals():
                conn.close()
            server_socket.close()
            self.root.after(0, self.stop_server)

if __name__ == "__main__":
    root = tk.Tk()
    root.geometry("300x150")
    app = AudioServerApp(root)
    root.mainloop()