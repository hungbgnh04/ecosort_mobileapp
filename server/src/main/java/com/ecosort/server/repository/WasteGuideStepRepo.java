package com.ecosort.server.repository;

import com.ecosort.server.domain.WasteGuide;
import com.ecosort.server.domain.WasteGuideStep;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface WasteGuideStepRepo extends JpaRepository<WasteGuideStep, Long> {
    List<WasteGuideStep> findByGuideOrderByOrderAsc(WasteGuide guide);
}
