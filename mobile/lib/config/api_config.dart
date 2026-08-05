/// API Configuration
library;

/// 
/// Update the baseUrl based on your development environment:
/// 
/// - iOS Simulator: Use 'http://localhost:5000/api'
/// - Android Emulator: Use 'http://10.0.2.2:5000/api'
/// - Physical Device: Use your computer's IP address, e.g., 'http://192.168.1.100:5000/api'
/// 
/// To find your computer's IP address:
/// - macOS/Linux: Run `ifconfig` or `ip addr` in terminal
/// - Windows: Run `ipconfig` in command prompt
class ApiConfig {
  // Change this to match your backend URL
  static const String baseUrl = 'http://localhost:5001/api';
  
  // For Android Emulator, uncomment the line below:
  // static const String baseUrl = 'http://10.0.2.2:5000/api';
  
  // For Physical Device, replace with your computer's IP:
  // static const String baseUrl = 'http://192.168.1.100:5000/api';
}



