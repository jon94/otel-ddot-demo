package com.example.demo;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.client.RestTemplate;

import java.util.HashMap;
import java.util.Map;
import java.util.Random;
import java.util.concurrent.TimeUnit;

@RestController
@RequestMapping("/api")
public class DemoController {

    private static final Logger logger = LoggerFactory.getLogger(DemoController.class);
    private final Random random = new Random();
    private final RestTemplate restTemplate = new RestTemplate();

    /**
     * Simple hello endpoint
     */
    @GetMapping("/hello")
    public Map<String, String> hello(@RequestParam(defaultValue = "World") String name) {
        logger.info("Hello endpoint called with name: {}", name);
        
        Map<String, String> response = new HashMap<>();
        response.put("message", "Hello, " + name + "!");
        response.put("service", "otel-demo");
        return response;
    }

    /**
     * Endpoint that simulates some work with variable latency
     */
    @GetMapping("/work")
    public Map<String, Object> doWork() throws InterruptedException {
        logger.info("Starting work simulation");
        
        // Simulate variable processing time (50-500ms)
        int processingTime = 50 + random.nextInt(450);
        TimeUnit.MILLISECONDS.sleep(processingTime);
        
        logger.info("Work completed in {}ms", processingTime);
        
        Map<String, Object> response = new HashMap<>();
        response.put("status", "completed");
        response.put("processingTimeMs", processingTime);
        return response;
    }

    /**
     * Endpoint that creates a chain of internal calls (demonstrates distributed tracing)
     */
    @GetMapping("/chain")
    public Map<String, Object> chain(@RequestParam(defaultValue = "3") int depth) throws InterruptedException {
        logger.info("Chain endpoint called with depth: {}", depth);
        
        Map<String, Object> response = new HashMap<>();
        response.put("depth", depth);
        response.put("service", "otel-demo");
        
        // Simulate some processing
        int processingTime = 20 + random.nextInt(80);
        TimeUnit.MILLISECONDS.sleep(processingTime);
        response.put("processingTimeMs", processingTime);
        
        if (depth > 1) {
            // Call ourselves to create a trace chain
            try {
                String nextUrl = "http://localhost:8080/api/chain?depth=" + (depth - 1);
                @SuppressWarnings("unchecked")
                Map<String, Object> nextResponse = restTemplate.getForObject(nextUrl, Map.class);
                response.put("next", nextResponse);
            } catch (Exception e) {
                logger.warn("Failed to call next in chain: {}", e.getMessage());
                response.put("nextError", e.getMessage());
            }
        }
        
        return response;
    }

    /**
     * Endpoint that randomly fails (for error tracing)
     */
    @GetMapping("/risky")
    public ResponseEntity<Map<String, Object>> riskyOperation() throws InterruptedException {
        logger.info("Risky operation called");
        
        // Simulate some work
        TimeUnit.MILLISECONDS.sleep(50 + random.nextInt(100));
        
        Map<String, Object> response = new HashMap<>();
        
        // 30% chance of failure
        if (random.nextDouble() < 0.3) {
            logger.error("Risky operation failed!");
            response.put("status", "error");
            response.put("message", "Random failure occurred");
            return ResponseEntity.status(500).body(response);
        }
        
        response.put("status", "success");
        response.put("message", "Operation completed successfully");
        return ResponseEntity.ok(response);
    }

    /**
     * Health check endpoint
     */
    @GetMapping("/health")
    public Map<String, String> health() {
        Map<String, String> response = new HashMap<>();
        response.put("status", "healthy");
        return response;
    }
}

