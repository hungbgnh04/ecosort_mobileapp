package com.ecosort.server.service;

import com.ecosort.server.common.ApiException;
import com.ecosort.server.domain.User;
import com.ecosort.server.repository.UserRepository;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class SessionUserService {
    private final UserRepository users;

    public SessionUserService(UserRepository users) {
        this.users = users;
    }

    public User requireUser(HttpServletRequest request) {
        String email = request.getHeader("X-Demo-User-Email");
        if (email == null || email.isBlank()) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "Missing user email header for demo mode.");
        }
        return users.findByEmail(email.trim())
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "User not found: " + email));
    }
}
