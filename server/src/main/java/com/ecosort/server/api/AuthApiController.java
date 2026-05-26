package com.ecosort.server.api;

import com.ecosort.server.domain.User;
import com.ecosort.server.repository.UserRepository;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/auth")
public class AuthApiController {
    private final UserRepository users;

    public AuthApiController(UserRepository users) {
        this.users = users;
    }

    @PostMapping("/sync")
    @Transactional
    public UserDto sync(@Valid @RequestBody SyncUserRequest body) {
        User user = users.findByEmail(body.email()).orElseGet(User::new);
        user.setEmail(body.email());
        user.setDisplayName(body.displayName());
        user.setFirebaseUid(body.firebaseUid() == null || body.firebaseUid().isBlank() ? body.email() : body.firebaseUid());
        user.setPhotoUrl(body.photoUrl());
        user.setStatus("ACTIVE");
        user.touch();
        return UserDto.from(users.save(user));
    }

    public record SyncUserRequest(
            @NotBlank String displayName,
            @NotBlank @Email String email,
            String firebaseUid,
            String photoUrl
    ) {}

    public record UserDto(Long id, String displayName, String email, String photoUrl, Integer totalPoints) {
        static UserDto from(User user) {
            return new UserDto(user.getId(), user.getDisplayName(), user.getEmail(), user.getPhotoUrl(), user.getTotalPoints());
        }
    }
}
