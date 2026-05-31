package com.ecosort.server.repository;

import com.ecosort.server.domain.PointTransaction;
import com.ecosort.server.domain.User;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PointTransactionRepo extends JpaRepository<PointTransaction, Long> {
    List<PointTransaction> findByUserOrderByCreatedAtDesc(User user);
    boolean existsByUserAndSourceTypeAndSourceId(User user, String sourceType, Long sourceId);
}
