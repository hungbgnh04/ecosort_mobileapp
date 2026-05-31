package com.ecosort.server.repository;

import com.ecosort.server.domain.CommunityEvent;
import com.ecosort.server.domain.EventParticipant;
import com.ecosort.server.domain.User;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.List;

public interface EventParticipantRepo extends JpaRepository<EventParticipant, Long> {
    Optional<EventParticipant> findByEventAndUser(CommunityEvent event, User user);
    List<EventParticipant> findByEventOrderByRegisteredAtAsc(CommunityEvent event);
    long countByEventAndStatusIn(CommunityEvent event, List<String> statuses);
}
